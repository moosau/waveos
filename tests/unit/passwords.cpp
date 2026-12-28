#include "AccountAuth.h"
#include "Keyring.h"
#include "PasswordModel.h"
#include <QtTest>

// Only the OS password check is simulated. The Secret Service is real.
bool authenticateAccount(const QString &password, const std::atomic_bool &cancelled)
{
    if (password == QStringLiteral("slow")) {
        for (int i = 0; i < 15 && !cancelled; ++i) QThread::msleep(10);
        return true;
    }
    return password == QStringLiteral("fixture");
}

class PasswordsTest : public QObject
{
    Q_OBJECT
private slots:
    void initTestCase()
    {
        // No test may contact the developer's real keyring.
        QVERIFY(qEnvironmentVariableIsSet("WAVEOS_PRIVATE_KEYRING"));
    }

    void verificationCodes()
    {
        // RFC 6238 appendix B, SHA-1 fixture at 59 seconds.
        const QString link = QStringLiteral("otpauth://totp/Test?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&digits=8");
        QCOMPARE(Keyring::codePeriod(link), 30);
        QCOMPARE(Keyring::codeAt(link, 59000), QStringLiteral("94287082"));
        QVERIFY(Keyring::codeAt("invalid", 59000).isEmpty());
    }

    void dismissedPrompt()
    {
        SecretPrompt prompt;
        prompt.finish(true, QDBusVariant());
        QVERIFY(prompt.completed);
        QVERIFY(!prompt.accepted);
    }

    void promptedCreation()
    {
        SecretPrompt prompt;
        const QDBusObjectPath item(QStringLiteral("/collection/item"));
        prompt.finish(false, QDBusVariant(QVariant::fromValue(item)));
        prompt.finish(true, QDBusVariant());
        QVERIFY(prompt.accepted);
        QCOMPARE(prompt.created.path(), item.path());
    }

    void lockDuringRequest()
    {
        PasswordModel model;
        model.unlock("slow");
        QVERIFY(model.busy());
        model.lock();
        QVERIFY(!model.unlocked());
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.unlocked());
        QVERIFY(model.entries().isEmpty());
        model.unlock("fixture");
        QTRY_VERIFY(model.unlocked());
        model.lock();
        QTRY_VERIFY(!model.busy());
    }

    void roundTrip()
    {
        QVERIFY(qEnvironmentVariableIsSet("WAVEOS_PRIVATE_KEYRING"));
        Keyring ring;
        QVERIFY(!ring.unlock("wrong"));
        QVERIFY(ring.save({}).isEmpty());
        QVERIFY(ring.unlock("fixture"));
        QVERIFY(ring.entries().isEmpty());
        const QString path = ring.save({{"title", "Test"}, {"user", "Example"}, {"password", "first"}});
        QVERIFY2(!path.isEmpty(), qPrintable(ring.problem()));
        QCOMPARE(ring.entries().size(), 1);
        auto item = ring.entries().first().toMap();
        QCOMPARE(item["password"].toString(), QString("first"));
        item["password"] = "second";
        QCOMPARE(ring.save(item), path);
        ring.lock();
        QVERIFY(ring.entries().isEmpty());
        ring.erase(path);
        QVERIFY(ring.unlock("fixture"));
        QCOMPARE(ring.entries().size(), 1);
        QCOMPARE(ring.entries().first().toMap()["password"].toString(), QString("second"));
        QTemporaryDir csv;
        QVERIFY(csv.isValid());
        const auto file = csv.filePath("fixture.csv");
        const auto link = Keyring::codeLink("JBSWY3DPEHPK3PXP", "Test", "Example");
        QVERIFY(!link.isEmpty());
        QVERIFY(ring.setCode(path, link));
        QCOMPARE(ring.entries().first().toMap()["code"].toString(), link);
        QVERIFY(!ring.setCode("/missing", link));
        QCOMPARE(ring.exportCsv(csv.path()), -1);
        QCOMPARE(ring.exportCsv(file), 1);
        QFile saved(file);
        QVERIFY(saved.open(QIODevice::ReadOnly));
        const auto original = saved.readAll();
        saved.close();
        ring.cancel();
        QCOMPARE(ring.exportCsv(file), -1);
        ring.resetCancellation();
        QVERIFY(saved.open(QIODevice::ReadOnly));
        QCOMPARE(saved.readAll(), original);
        saved.close();
        QVERIFY(!(QFile::permissions(file) & (QFile::ReadOther | QFile::ReadGroup)));
        ring.remove(path);
        QVERIFY(ring.entries().first().toMap()["deleted"].toLongLong() > 0);
        ring.recover(path);
        QCOMPARE(ring.entries().first().toMap()["deleted"].toLongLong(), 0);
        ring.erase(path);
        QVERIFY(ring.entries().isEmpty());
        QCOMPARE(ring.exportCsv(file + "/unwritable"), -1);
        QCOMPARE(ring.importCsv(file + "/missing"), -1);
        QCOMPARE(ring.importCsv(file), 1);
        QCOMPARE(ring.entries().size(), 1);
        QCOMPARE(ring.entries().first().toMap()["password"].toString(), QString("second"));
        QCOMPARE(ring.entries().first().toMap()["code"].toString(), link);
        ring.erase(ring.entries().first().toMap()["path"].toString());
    }

    void providerRestart()
    {
        // keyring.sh owns this entire temporary login session.
        PasswordModel model;
        model.unlock("fixture");
        QTRY_VERIFY(model.unlocked());
        model.save({{"title", "Temporary"}, {"user", "Example"}, {"password", "test"}}, {});
        QTRY_VERIFY(!model.busy());
        QVERIFY(!model.entries().isEmpty());
        QProcess replacement;
        replacement.start("gnome-keyring-daemon", {"--replace", "--unlock", "--components=secrets"});
        QVERIFY(replacement.waitForStarted());
        replacement.write("fixture");
        replacement.closeWriteChannel();
        QVERIFY(replacement.waitForFinished(5000));
        QCOMPARE(replacement.exitCode(), 0);
        QTRY_VERIFY(!model.unlocked() && !model.busy());
        QVERIFY(model.entries().isEmpty());
        QVERIFY(model.networks().isEmpty());
        model.unlock("fixture");
        QTRY_VERIFY(model.unlocked() && !model.busy());
        QVERIFY(!model.entries().isEmpty());
    }
};

QTEST_GUILESS_MAIN(PasswordsTest)
#include "passwords.moc"

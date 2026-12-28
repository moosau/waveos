#include "Apps.h"

#include <QtTest>

class LauncherTest : public QObject
{
    Q_OBJECT
private slots:
    void tryExec()
    {
        QTemporaryDir home;
        QVERIFY(home.isValid());
        const QByteArray root = home.path().toUtf8();
        qputenv("XDG_DATA_HOME", root);
        qputenv("XDG_CONFIG_HOME", root);
        qputenv("XDG_DATA_DIRS", root + "/empty");
        qputenv("PATH", root);
        QVERIFY(QDir(home.path()).mkdir("applications"));
        QFile entry(home.filePath("applications/waveos-installer.desktop"));
        QVERIFY(entry.open(QIODevice::WriteOnly));
        entry.write("[Desktop Entry]\nType=Application\nName=Install WaveOS\nTryExec=calamares\nExec=calamares\n");
        entry.close();
        QVERIFY(Apps().all().isEmpty());
        QFile tool(home.filePath("calamares"));
        QVERIFY(tool.open(QIODevice::WriteOnly));
        tool.close();
        QVERIFY(Apps().all().isEmpty());
        QVERIFY(tool.setPermissions(QFileDevice::ReadOwner | QFileDevice::ExeOwner));
        QCOMPARE(Apps().all().size(), 1);
        QVERIFY(tool.remove());
        QVERIFY(Apps().all().isEmpty());

        // An override must hide a lower priority entry, even if TryExec fails.
        QVERIFY(QDir(home.path()).mkpath("empty/applications"));
        QFile fallback(home.filePath("empty/applications/waveos-installer.desktop"));
        QVERIFY(fallback.open(QIODevice::WriteOnly));
        fallback.write("[Desktop Entry]\nType=Application\nName=Fallback\nExec=true\n");
        fallback.close();
        QVERIFY(Apps().all().isEmpty());
        QVERIFY(entry.remove());
        QCOMPARE(Apps().all().size(), 1);
        QLocale::setDefault(QLocale(QStringLiteral("fr_FR")));
        qputenv("XDG_CURRENT_DESKTOP", "KDE");
        QVERIFY(entry.open(QIODevice::WriteOnly));
        entry.write("[Desktop Entry]\nType=Application\nName=Original\nName[fr]=Essai\nExec=true\nOnlyShowIn=KDE;\n");
        entry.close();
        QCOMPARE(Apps().all().first().toMap()["name"].toString(), QString("Essai"));
        qputenv("XDG_CURRENT_DESKTOP", "Other");
        QVERIFY(Apps().all().isEmpty());
    }
};

QTEST_GUILESS_MAIN(LauncherTest)
#include "launcher.moc"

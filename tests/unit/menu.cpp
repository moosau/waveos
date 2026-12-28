#include "AppMenu.h"
#include <QDBusConnection>
#include <QDBusArgument>
#include <QDBusVariant>
#include <QDBusMessage>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QtTest>

// An independent bus connection allows replies to arrive after focus changes.
class Provider : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "com.canonical.dbusmenu")
public:
    int shown = 0;
    int layouts = 0;
    QDBusConnection bus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, "provider");
public slots:
    void AboutToShow(int, const QDBusMessage &message)
    {
        ++shown;
        message.setDelayedReply(true);
        QTimer::singleShot(120, this, [this, message] { bus.send(message.createReply(false)); });
    }
    void GetLayout(int parent, int, const QStringList &, const QDBusMessage &message)
    {
        ++layouts;
        message.setDelayedReply(true);
        QDBusArgument child;
        child.beginStructure();
        child << 42 << QVariantMap{{"label", "_File"}} << QVariantList{};
        child.endStructure();
        QDBusArgument root;
        root.beginStructure();
        root << parent << QVariantMap{} << QVariantList{QVariant::fromValue(child)};
        root.endStructure();
        bus.send(message.createReply(QVariantList{1u, QVariant::fromValue(root)}));
    }
};

class MenuTest : public QObject
{
    Q_OBJECT
private slots:
    void delayedReply()
    {
        Provider provider;
        QVERIFY(provider.bus.registerService("org.waveos.TestMenu"));
        QVERIFY(provider.bus.registerObject("/Menu", &provider, QDBusConnection::ExportAllSlots));
        qmlRegisterType<AppMenu>("WaveOSTest", 1, 0, "AppMenu");
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData(R"(import WaveOSTest 1.0
            AppMenu {
                property int callbacks: 0
                function ask() {
                    requestEntries(1, entries => {
                        if (entries.length === 1 && entries[0].id === 42 && entries[0].label === "File")
                            callbacks++;
                    });
                }
            })", QUrl());
        QScopedPointer<QObject> object(component.create());
        QVERIFY2(object, qPrintable(component.errorString()));
        auto *menu = qobject_cast<AppMenu *>(object.data());
        QVERIFY(menu);
        menu->setPath("/Menu");
        menu->setService("org.waveos.TestMenu");
        QVERIFY(QMetaObject::invokeMethod(menu, "ask"));
        QTRY_COMPARE_WITH_TIMEOUT(provider.shown, 2, 1000);
        QCOMPARE(provider.layouts, 0);
        menu->setService("");
        QTest::qWait(200);
        QCOMPARE(provider.layouts, 0);
        QCOMPARE(menu->property("callbacks").toInt(), 0);
        menu->setService("org.waveos.TestMenu");
        QVERIFY(QMetaObject::invokeMethod(menu, "ask"));
        QTRY_COMPARE_WITH_TIMEOUT(menu->property("callbacks").toInt(), 1, 1500);
        QTRY_COMPARE_WITH_TIMEOUT(provider.layouts, 2, 1500);
        QTRY_COMPARE_WITH_TIMEOUT(menu->titles().size(), 1, 1500);
        QCOMPARE(menu->titles().first().toMap().value("label").toString(), QString("File"));
    }
};
QTEST_GUILESS_MAIN(MenuTest)
#include "menu.moc"

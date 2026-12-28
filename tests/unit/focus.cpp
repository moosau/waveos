#include "../../framework/FocusSchedule.h"
#include <KConfig>
#include <QtTest>

class FocusTest : public QObject {
    Q_OBJECT
    const QDateTime now{QDate(2026, 12, 31), QTime(22, 0)};
private Q_SLOTS:
    void boundaries()
    {
        using FocusSchedule::scheduledEnd;
        QCOMPARE(scheduledEnd(now, 1320, 420), now.addDays(1).addSecs(-15 * 3600));
        QCOMPARE(scheduledEnd(now.addSecs(7200), 1320, 420), now.addSecs(9 * 3600));
        QVERIFY(!scheduledEnd(now.addSecs(9 * 3600), 1320, 420).isValid());
        QVERIFY(scheduledEnd(now, 1200, 1380).isValid());
        QVERIFY(!scheduledEnd(now, 1320, 1320).isValid());
        QVERIFY(!scheduledEnd(now, -1, 1440).isValid());
    }
    void daylightSaving()
    {
        using FocusSchedule::scheduledEnd;
        const QTimeZone zone("America/New_York");
        QVERIFY(zone.isValid());
        const QDateTime spring(QDate(2026, 3, 8), QTime(1, 45), zone);
        QCOMPARE(scheduledEnd(spring, 1320, 150), spring.addSecs(45 * 60));
        QCOMPARE(scheduledEnd(spring.addSecs(1200), 1320, 150), spring.addSecs(45 * 60));
        const QDateTime autumn(QDate(2026, 11, 1), QTime(0, 45), zone);
        QCOMPARE(scheduledEnd(autumn, 1320, 90), autumn.addSecs(45 * 60));
        QVERIFY(!scheduledEnd(autumn.addSecs(90 * 60), 1320, 90).isValid());
        QCOMPARE(scheduledEnd(autumn.addSecs(90 * 60), 90, 180).time(), QTime(3, 0));
    }
    void overrides()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        KConfig config(tmp.filePath("focusrc"), KConfig::SimpleConfig);
        KConfigGroup group(&config, "DoNotDisturb");
        using namespace FocusSchedule;
        setManual(group, now, 15);
        QVERIFY(active(group, now.addSecs(899)));
        QVERIFY(!active(group, now.addSecs(900)));
        group.writeEntry("WaveSchedule", true);
        QVERIFY(active(group, now.addSecs(900)));
        setManual(group, now, 0);
        QVERIFY(!active(group, now.addSecs(7200)));
        QVERIFY(active(group, now.addDays(1)));
        setManual(group, now, -1);
        QVERIFY(active(group, now.addSecs(12 * 3600)));
    }
};
QTEST_GUILESS_MAIN(FocusTest)
#include "focus.moc"

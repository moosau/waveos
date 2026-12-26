#include "ContentLines.h"
#include "Eds.h"
#include "PimCalendar.h"
#include "PimContacts.h"
#include "PimSources.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDateTime>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QHash>
#include <QLocale>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>

// waveos-calendar-agent: tells of events and reminders when their alerts are due, whether
// or not Calendar or Reminders is open. It runs from the
// session's start, watches every calendar and list in Evolution Data Server through EDS's
// own reminder watcher (which knows each alert's time, repeats included, and remembers what
// was told and snoozed across restarts) and shows each as a notification in the shell's
// Notification Center, from Calendar or Reminders, with Snooze (and, for a reminder, Mark
// as Completed). It stands in for Evolution's own alarm notifier, whose windows are
// GNOME's.
namespace
{
const QString service = QStringLiteral("org.freedesktop.Notifications");
const QString path = QStringLiteral("/org/freedesktop/Notifications");
// How long Snooze puts an alert off: Calendar's for 5 minutes, Reminders' for 15.
constexpr int eventSnooze = 5 * 60;
constexpr int taskSnooze = 15 * 60;

class Agent : public QObject
{
    Q_OBJECT

public:
    Agent()
        : m_bus(QDBusConnection::sessionBus())
    {
        m_bus.connect(service, path, service, QStringLiteral("ActionInvoked"), this, SLOT(actionInvoked(uint, QString)));
        m_bus.connect(service, path, service, QStringLiteral("NotificationClosed"), this, SLOT(closed(uint, uint)));
        m_tasks.setKind(QStringLiteral("tasks"));
    }

    bool start()
    {
        ESourceRegistry *registry = Eds::registry();
        if (!registry) {
            qWarning("No calendars: %s", qPrintable(Eds::error()));
            return false;
        }
        const Eds::Api &eds = Eds::api();
        m_watcher = eds.e_reminder_watcher_new(registry);
        eds.e_reminder_watcher_set_default_zone(m_watcher, Eds::localZone());
        g_signal_connect(m_watcher, "triggered", G_CALLBACK(&Agent::triggered), this);
        return true;
    }

private Q_SLOTS:
    void actionInvoked(uint id, const QString &action)
    {
        auto found = m_shown.find(id);
        if (found == m_shown.end()) {
            return;
        }
        const Shown shown = found.value();
        const Eds::Api &eds = Eds::api();
        if (action == QLatin1String("snooze")) {
            eds.e_reminder_watcher_snooze(m_watcher, shown.data,
                                          QDateTime::currentSecsSinceEpoch() + (shown.task ? taskSnooze : eventSnooze));
            forget(id, false);
            close(id);
            return;
        }
        if (action == QLatin1String("complete")) {
            m_tasks.setTaskCompleted(shown.source, shown.uid, true);
        } else if (action == QLatin1String("default")) {
            QProcess::startDetached(shown.task ? QStringLiteral("waveos-reminders") : QStringLiteral("waveos-calendar"),
                                    shown.task ? QStringList{} : QStringList{QStringLiteral("--date"), shown.when.toString(Qt::ISODate)});
        }
        forget(id, true);
    }

    void closed(uint id, uint reason)
    {
        // Closed by the user (2): done with. Gone otherwise (it went into the Notification
        // Center), it is done with too: it was told.
        Q_UNUSED(reason);
        forget(id, true);
    }

private:
    struct Shown {
        EReminderData *data = nullptr;
        bool task = false;
        QString source;
        QString uid;
        QDateTime when;
    };

    static void triggered(EReminderWatcher *, const GSList *reminders, gboolean, gpointer self)
    {
        for (const GSList *each = reminders; each; each = each->next) {
            static_cast<Agent *>(self)->show(static_cast<const EReminderData *>(each->data));
        }
    }

    void show(const EReminderData *data)
    {
        const Eds::Api &eds = Eds::api();
        ECalComponent *component = eds.e_reminder_data_get_component(data);
        const ContentLines::Component lines = ContentLines::Component::parse(
            Eds::fromUtf8Free(eds.i_cal_component_as_ical_string(eds.e_cal_component_get_icalcomponent(component))));
        const bool task = lines.kind == QLatin1String("VTODO");
        // An alert that was already past when the event was made or last changed (an
        // event put in yesterday with an alert) was never missed: it is not told of.
        const time_t alertTime = eds.e_cal_component_alarm_instance_get_time(eds.e_reminder_data_get_instance(data));
        if (const ContentLines::Property *changed = lines.find(QStringLiteral("LAST-MODIFIED"))) {
            if (alertTime > 0 && alertTime + 60 < ContentLines::readTime(*changed).toSecsSinceEpoch()) {
                GError *failure = nullptr;
                eds.e_reminder_watcher_dismiss_sync(m_watcher, data, nullptr, &failure);
                g_clear_error(&failure);
                return;
            }
        }
        const QString title = ContentLines::unescape(lines.value(QStringLiteral("SUMMARY")));
        const QString location = ContentLines::unescape(lines.value(QStringLiteral("LOCATION")));
        const ECalComponentAlarmInstance *instance = eds.e_reminder_data_get_instance(data);
        const time_t occurs = eds.e_cal_component_alarm_instance_get_occur_start(instance);
        QDateTime when = QDateTime::fromSecsSinceEpoch(occurs);
        bool allDay = false;
        if (const ContentLines::Property *start = lines.find(task ? QStringLiteral("DUE") : QStringLiteral("DTSTART"))) {
            const QDateTime written = ContentLines::readTime(*start, &allDay);
            // A reminder's alert has no occurrence of its own: it is due when it says.
            if (occurs <= 0 || task) {
                when = written;
            }
        }

        // The words used: the time it starts (or "All day"), "Today at" or the date for
        // another day, then the place.
        const QLocale locale;
        QString day;
        if (when.date() == QDate::currentDate()) {
            day = QStringLiteral("Today");
        } else if (when.date() == QDate::currentDate().addDays(1)) {
            day = QStringLiteral("Tomorrow");
        } else {
            day = locale.toString(when.date(), QStringLiteral("dddd, d MMMM"));
        }
        QString body = allDay ? day + (task ? QString() : QStringLiteral(", all day"))
                              : day + QStringLiteral(" at ") + locale.toString(when.time(), QLocale::ShortFormat);
        if (!location.isEmpty()) {
            body += QLatin1Char('\n') + location;
        }

        QStringList actions = {QStringLiteral("default"), QStringLiteral("Show")};
        if (task) {
            actions << QStringLiteral("complete") << QStringLiteral("Mark as Completed");
        }
        actions << QStringLiteral("snooze") << QStringLiteral("Snooze");
        QVariantMap hints{{QStringLiteral("desktop-entry"), task ? QStringLiteral("org.waveos.Reminders") : QStringLiteral("org.waveos.Calendar")},
                          {QStringLiteral("category"), task ? QStringLiteral("x-waveos.reminder") : QStringLiteral("x-waveos.event")},
                          {QStringLiteral("urgency"), uchar(1)}};
        QDBusInterface notifications(service, path, service, m_bus);
        // An alert stays until it is dealt with, as Calendar's do (alerts, not banners).
        const QDBusReply<uint> reply = notifications.call(QStringLiteral("Notify"), task ? QStringLiteral("Reminders") : QStringLiteral("Calendar"),
                                                          uint(0), QString(), title.isEmpty() ? QStringLiteral("New Event") : title,
                                                          body, actions, hints, 0);
        if (!reply.isValid()) {
            return;
        }
        Shown shown;
        shown.data = eds.e_reminder_data_copy(data);
        shown.task = task;
        shown.source = QString::fromUtf8(eds.e_reminder_data_get_source_uid(data));
        shown.uid = lines.value(QStringLiteral("UID"));
        shown.when = when;
        m_shown.insert(reply.value(), shown);
    }

    void forget(uint id, bool dismiss)
    {
        auto found = m_shown.find(id);
        if (found == m_shown.end()) {
            return;
        }
        const Eds::Api &eds = Eds::api();
        if (dismiss) {
            GError *failure = nullptr;
            eds.e_reminder_watcher_dismiss_sync(m_watcher, found->data, nullptr, &failure);
            g_clear_error(&failure);
        }
        eds.e_reminder_data_free(found->data);
        m_shown.erase(found);
    }

    void close(uint id)
    {
        QDBusInterface notifications(service, path, service, m_bus);
        notifications.call(QDBus::NoBlock, QStringLiteral("CloseNotification"), id);
    }

    QDBusConnection m_bus;
    EReminderWatcher *m_watcher = nullptr;
    QHash<uint, Shown> m_shown;
    PimCalendar m_tasks;
};

// Search's contacts: the name, company, e-mail addresses and numbers of everyone in the
// address books, written to ~/.cache/waveos/contacts-index.json whenever they change, for
// the shell to search (it has no way to EDS of its own). Opened, a contact is shown by
// Contacts (waveos-contacts contact:<uid>).
class ContactsIndex : public QObject
{
public:
    ContactsIndex()
    {
        m_books.setKind(QStringLiteral("contacts"));
        connect(&m_books, &PimSources::changed, this, &ContactsIndex::follow);
        connect(&m_people, &PimContacts::changed, this, &ContactsIndex::write);
        follow();
    }

private:
    void follow()
    {
        QStringList uids;
        for (const QVariant &each : m_books.sources()) {
            uids.append(each.toMap().value(QStringLiteral("uid")).toString());
        }
        m_people.setSources(uids);
    }
    void write()
    {
        QJsonArray list;
        for (const QVariant &each : m_people.contacts()) {
            const QVariantMap c = each.toMap();
            QJsonArray emails;
            for (const QVariant &e : c.value(QStringLiteral("emails")).toList()) {
                emails.append(e.toMap().value(QStringLiteral("value")).toString());
            }
            QJsonArray phones;
            for (const QVariant &p : c.value(QStringLiteral("phones")).toList()) {
                phones.append(p.toMap().value(QStringLiteral("value")).toString());
            }
            list.append(QJsonObject{{QStringLiteral("uid"), c.value(QStringLiteral("uid")).toString()},
                                    {QStringLiteral("name"), c.value(QStringLiteral("name")).toString()},
                                    {QStringLiteral("company"), c.value(QStringLiteral("company")).toString()},
                                    {QStringLiteral("emails"), emails},
                                    {QStringLiteral("phones"), phones}});
        }
        const QString folder = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos");
        QDir().mkpath(folder);
        QSaveFile file(folder + QStringLiteral("/contacts-index.json"));
        if (file.open(QIODevice::WriteOnly)) {
            file.write(QJsonDocument(list).toJson(QJsonDocument::Compact));
            file.commit();
        }
    }

    PimSources m_books;
    PimContacts m_people;
};
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("waveos-calendar-agent"));
    // One for the session.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.registerService(QStringLiteral("org.waveos.CalendarAgent"))) {
        return 0;
    }
    Agent agent;
    if (!agent.start()) {
        return 1;
    }
    ContactsIndex index;
    return app.exec();
}

#include "agent.moc"

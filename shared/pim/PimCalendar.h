#pragma once

#include <QDateTime>
#include <QHash>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

using ECalClient = struct _ECalClient;
using ECalClientView = struct _ECalClientView;

namespace ContentLines
{
struct Component;
}

// The events of calendars, or the reminders of lists (to-dos, VTODO), kept by Evolution
// Data Server: on this computer, on a CalDAV server (EDS keeps a copy and sends changes),
// subscribed to, or the birthdays of the address books. Repeating events are laid out by
// EDS into their occurrences; changes made anywhere (another app, the server) come back
// as `changed`.
class PimCalendar : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // "events" or "tasks".
    Q_PROPERTY(QString kind READ kind WRITE setKind NOTIFY kindChanged)
    // Goes up whenever anything in any calendar opened changes.
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

public:
    explicit PimCalendar(QObject *parent = nullptr);
    ~PimCalendar() override;

    QString kind() const { return m_kind; }
    void setKind(const QString &kind);
    int revision() const { return m_revision; }
    QString error() const { return m_error; }

    // Events: every occurrence that touches the time between from and to, in the calendars
    // given. Each: {key, source, uid, rid, title, location, notes, url, start, end, allDay,
    // recurring, repeat, alarms (minutes before), attendees, organizer, readOnly}.
    Q_INVOKABLE QVariantList occurrences(const QDateTime &from, const QDateTime &to, const QStringList &sources);
    // Events whose title, place or notes have the words, one for each event, by its start.
    Q_INVOKABLE QVariantList search(const QString &text, const QStringList &sources);
    // Makes or changes an event: {source, uid ("" for a new one), rid, scope ("all", "this",
    // "future"), originalStart, title, location, notes, url, allDay, start, end, repeat
    // (an RRULE, "" for none), alarms, newSource}. Its uid, or "" (error says why).
    Q_INVOKABLE QString saveEvent(const QVariantMap &event);
    Q_INVOKABLE bool removeEvent(const QString &source, const QString &uid, const QString &rid, const QString &scope);

    // Reminders: every one in the lists given: {source, uid, title, notes, url, due,
    // dueAllDay, completed, completedAt, priority, flagged, parent, created, repeat}.
    Q_INVOKABLE QVariantList tasks(const QStringList &sources);
    Q_INVOKABLE QString saveTask(const QVariantMap &task);
    Q_INVOKABLE bool removeTask(const QString &source, const QString &uid);
    Q_INVOKABLE bool setTaskCompleted(const QString &source, const QString &uid, bool completed);

    Q_INVOKABLE bool isReadOnly(const QString &source);
    // Asks the servers of the calendars open for what changed there.
    Q_INVOKABLE void refresh();
    // An .ics file's events (or to-dos) put into a calendar: how many.
    Q_INVOKABLE int importFile(const QString &path, const QString &source);
    // A calendar written out as an .ics file.
    Q_INVOKABLE bool exportFile(const QString &source, const QString &path);

Q_SIGNALS:
    void kindChanged();
    void changed();
    void errorChanged();

private:
    struct Client {
        ECalClient *client = nullptr;
        ECalClientView *view = nullptr;
        bool failed = false;
    };
    ECalClient *client(const QString &source);
    QList<ContentLines::Component> objects(ECalClient *client, const QString &sexp);
    bool create(ECalClient *client, const ContentLines::Component &component, QString *uid = nullptr);
    bool modify(ECalClient *client, const ContentLines::Component &component, int scope);
    void fail(const QString &message);
    void bump();

    QString m_kind = QStringLiteral("events");
    QHash<QString, Client> m_clients;
    int m_revision = 0;
    QString m_error;
    QTimer m_later;
};

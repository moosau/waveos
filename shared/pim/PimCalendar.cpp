#include "PimCalendar.h"
#include "ContentLines.h"
#include "Eds.h"

#include <QFile>
#include <QRegularExpression>
#include <QSet>
#include <QTimeZone>
#include <QUuid>

using ContentLines::Component;
using ContentLines::Property;

namespace
{
void viewChanged(gpointer, gpointer, gpointer self)
{
    static_cast<QTimer *>(self)->start();
}

// A duration (RFC 5545: -PT15M, P1D, -P1W) in seconds.
qint64 durationSeconds(const QString &text)
{
    static const QRegularExpression pattern(
        QStringLiteral("^([+-])?P(?:(\\d+)W)?(?:(\\d+)D)?(?:T(?:(\\d+)H)?(?:(\\d+)M)?(?:(\\d+)S)?)?$"));
    const QRegularExpressionMatch match = pattern.match(text.trimmed().toUpper());
    if (!match.hasMatch()) {
        return 0;
    }
    const qint64 seconds = match.captured(2).toLongLong() * 7 * 86400 + match.captured(3).toLongLong() * 86400
                         + match.captured(4).toLongLong() * 3600 + match.captured(5).toLongLong() * 60
                         + match.captured(6).toLongLong();
    return match.captured(1) == QLatin1String("-") ? -seconds : seconds;
}

QString durationText(qint64 seconds)
{
    QString text = seconds < 0 ? QStringLiteral("-P") : QStringLiteral("P");
    seconds = qAbs(seconds);
    if (seconds == 0) {
        return QStringLiteral("PT0S");
    }
    if (seconds % 86400 == 0) {
        return text + QString::number(seconds / 86400) + QLatin1Char('D');
    }
    text += QLatin1Char('T');
    if (seconds >= 3600) {
        text += QString::number(seconds / 3600) + QLatin1Char('H');
        seconds %= 3600;
    }
    if (seconds >= 60) {
        text += QString::number(seconds / 60) + QLatin1Char('M');
        seconds %= 60;
    }
    if (seconds > 0) {
        text += QString::number(seconds) + QLatin1Char('S');
    }
    return text;
}

QString text(const Component &component, const QString &name)
{
    return ContentLines::unescape(component.value(name));
}

void setText(Component &component, const QString &name, const QString &value)
{
    component.set(name, ContentLines::escape(value));
}

// What is common to an event's occurrences: its words, its repeating, its alerts, its
// invitees.
QVariantMap describe(const Component &component)
{
    QVariantMap map;
    map[QStringLiteral("uid")] = component.value(QStringLiteral("UID"));
    map[QStringLiteral("title")] = text(component, QStringLiteral("SUMMARY"));
    map[QStringLiteral("location")] = text(component, QStringLiteral("LOCATION"));
    map[QStringLiteral("notes")] = text(component, QStringLiteral("DESCRIPTION"));
    map[QStringLiteral("url")] = component.value(QStringLiteral("URL"));
    map[QStringLiteral("repeat")] = component.value(QStringLiteral("RRULE"));
    map[QStringLiteral("recurring")] = component.find(QStringLiteral("RRULE")) || component.find(QStringLiteral("RDATE"))
                                    || component.find(QStringLiteral("RECURRENCE-ID"));
    QVariantList alarms;
    for (const Component &child : component.children) {
        if (child.kind != QLatin1String("VALARM")) {
            continue;
        }
        const Property *trigger = child.find(QStringLiteral("TRIGGER"));
        if (!trigger) {
            continue;
        }
        if (trigger->param(QStringLiteral("VALUE")).compare(QLatin1String("DATE-TIME"), Qt::CaseInsensitive) == 0) {
            alarms.append(QVariantMap{{QStringLiteral("at"), ContentLines::readTime(*trigger)}});
        } else {
            alarms.append(QVariantMap{{QStringLiteral("before"), -durationSeconds(trigger->value) / 60}});
        }
    }
    map[QStringLiteral("alarms")] = alarms;
    QVariantList attendees;
    for (const Property *attendee : component.all(QStringLiteral("ATTENDEE"))) {
        QString address = attendee->value;
        address.remove(QRegularExpression(QStringLiteral("^mailto:"), QRegularExpression::CaseInsensitiveOption));
        attendees.append(QVariantMap{{QStringLiteral("name"), attendee->param(QStringLiteral("CN"))},
                                     {QStringLiteral("email"), address},
                                     {QStringLiteral("status"), attendee->param(QStringLiteral("PARTSTAT")).toLower()}});
    }
    map[QStringLiteral("attendees")] = attendees;
    QString organizer = component.value(QStringLiteral("ORGANIZER"));
    organizer.remove(QRegularExpression(QStringLiteral("^mailto:"), QRegularExpression::CaseInsensitiveOption));
    map[QStringLiteral("organizer")] = organizer;
    // How the event's start is written (its TZID, Z for UTC, "" for floating or a whole
    // day), which an occurrence's RECURRENCE-ID follows.
    if (const Property *start = component.find(QStringLiteral("DTSTART"))) {
        map[QStringLiteral("startZone")] = start->value.endsWith(QLatin1Char('Z')) ? QStringLiteral("Z") : start->param(QStringLiteral("TZID"));
    }
    map[QStringLiteral("rid")] = component.value(QStringLiteral("RECURRENCE-ID"));
    return map;
}

// An occurrence's RECURRENCE-ID as EDS knows it: its original start written as the
// event's start is.
QString recurrenceId(const QDateTime &start, bool allDay, const QString &zone)
{
    if (allDay) {
        return start.date().toString(QStringLiteral("yyyyMMdd"));
    }
    if (zone == QLatin1String("Z")) {
        return ContentLines::utcStamp(start);
    }
    const QDateTime there = zone.isEmpty() ? start.toLocalTime() : start.toTimeZone(ContentLines::zoneFor(zone));
    return there.toString(QStringLiteral("yyyyMMdd'T'HHmmss"));
}

// The moment a RECURRENCE-ID names, in the zone the event's start is written in.
QDateTime ridTime(const QString &rid, const QString &zone)
{
    Property property;
    property.name = QStringLiteral("RECURRENCE-ID");
    property.value = rid;
    if (!zone.isEmpty() && zone != QLatin1String("Z")) {
        property.params.append({QStringLiteral("TZID"), zone});
    }
    return ContentLines::readTime(property);
}

// An occurrence's start or end, as libical gives it.
QDateTime moment(ICalTime *time, bool *isDate)
{
    const Eds::Api &eds = Eds::api();
    *isDate = eds.i_cal_time_is_date(time);
    if (*isDate) {
        return QDateTime(QDate(eds.i_cal_time_get_year(time), eds.i_cal_time_get_month(time), eds.i_cal_time_get_day(time)),
                         QTime(0, 0));
    }
    ICalTimezone *zone = eds.i_cal_time_is_utc(time) ? eds.i_cal_timezone_get_utc_timezone() : eds.i_cal_time_get_timezone(time);
    const time_t seconds = eds.i_cal_time_as_timet_with_zone(time, zone ? zone : Eds::localZone());
    return QDateTime::fromSecsSinceEpoch(seconds);
}

struct Occurrences {
    QString source;
    // The events as stored (the occurrences EDS hands back have their times rewritten):
    // each by its uid, and its changed occurrences by uid and original start.
    QHash<QString, QVariantMap> masters;
    QHash<QString, QVariantMap> changed;
    QVariantList found;
};

QString changedKey(const QString &uid, qint64 seconds)
{
    return uid + QLatin1Char('|') + QString::number(seconds);
}

gboolean addOccurrence(ICalComponent *comp, ICalTime *start, ICalTime *end, gpointer data, GCancellable *, GError **)
{
    auto *occurrences = static_cast<Occurrences *>(data);
    const Eds::Api &eds = Eds::api();
    const QString uid = QString::fromUtf8(eds.i_cal_component_get_uid(comp));
    QVariantMap map;
    if (ICalTime *recurrence = eds.i_cal_component_get_recurrenceid(comp)) {
        if (eds.i_cal_time_get_year(recurrence) > 0) {
            bool date = false;
            const QDateTime original = moment(recurrence, &date);
            map = occurrences->changed.value(changedKey(uid, original.toSecsSinceEpoch()));
        }
        g_object_unref(recurrence);
    }
    bool startIsDate = false;
    const QDateTime startMoment = moment(start, &startIsDate);
    if (map.isEmpty()) {
        // A changed occurrence handed back without its RECURRENCE-ID: known by its start.
        map = occurrences->changed.value(changedKey(uid, startMoment.toSecsSinceEpoch()) + QStringLiteral("|start"));
    }
    if (map.isEmpty()) {
        map = occurrences->masters.value(uid);
    }
    if (map.isEmpty()) {
        map = describe(Component::parse(Eds::fromUtf8Free(eds.i_cal_component_as_ical_string(comp))));
    }
    const bool allDay = startIsDate;
    bool endDate = false;
    const QDateTime from = startMoment;
    QDateTime to = moment(end, &endDate);
    if (!to.isValid() || to < from) {
        to = allDay ? from.addDays(1) : from;
    }
    QString rid = map.value(QStringLiteral("rid")).toString();
    if (rid.isEmpty() && map.value(QStringLiteral("recurring")).toBool()) {
        rid = recurrenceId(from, allDay, map.value(QStringLiteral("startZone")).toString());
    }
    map[QStringLiteral("source")] = occurrences->source;
    map[QStringLiteral("rid")] = rid;
    map[QStringLiteral("key")] = occurrences->source + QLatin1Char('|') + uid + QLatin1Char('|') + rid
                               + QLatin1Char('|') + QString::number(from.toSecsSinceEpoch());
    map[QStringLiteral("start")] = from;
    map[QStringLiteral("end")] = to;
    map[QStringLiteral("allDay")] = allDay;
    occurrences->found.append(map);
    return TRUE;
}

QString sexpTime(const QDateTime &moment)
{
    return QStringLiteral("(make-time \"%1\")").arg(ContentLines::utcStamp(moment));
}

QString sexpString(const QString &text)
{
    QString escaped = text;
    escaped.replace(QLatin1Char('\\'), QStringLiteral("\\\\"));
    escaped.replace(QLatin1Char('"'), QStringLiteral("\\\""));
    return QLatin1Char('"') + escaped + QLatin1Char('"');
}

// An RRULE's next occurrence after `from`, for a repeating reminder: by its FREQ and
// INTERVAL alone, as Reminders' repeat choices are.
QDateTime nextOccurrence(const QString &rule, const QDateTime &from)
{
    QString freq;
    int interval = 1;
    for (const QString &part : rule.split(QLatin1Char(';'))) {
        const QString key = part.section(QLatin1Char('='), 0, 0).toUpper();
        const QString value = part.section(QLatin1Char('='), 1);
        if (key == QLatin1String("FREQ")) {
            freq = value.toUpper();
        } else if (key == QLatin1String("INTERVAL")) {
            interval = qMax(1, value.toInt());
        }
    }
    if (freq == QLatin1String("DAILY")) {
        return from.addDays(interval);
    }
    if (freq == QLatin1String("WEEKLY")) {
        return from.addDays(7 * interval);
    }
    if (freq == QLatin1String("MONTHLY")) {
        return from.addMonths(interval);
    }
    if (freq == QLatin1String("YEARLY")) {
        return from.addYears(interval);
    }
    return QDateTime();
}

Component alarm(const QString &description, const Property &trigger)
{
    Component component;
    component.kind = QStringLiteral("VALARM");
    component.set(QStringLiteral("ACTION"), QStringLiteral("DISPLAY"));
    component.set(QStringLiteral("DESCRIPTION"), ContentLines::escape(description));
    component.add(trigger);
    return component;
}

void removeAlarms(Component &component)
{
    for (int i = component.children.size() - 1; i >= 0; --i) {
        if (component.children.at(i).kind == QLatin1String("VALARM")) {
            component.children.removeAt(i);
        }
    }
}

void stamp(Component &component, bool created)
{
    const QString now = ContentLines::utcStamp(QDateTime::currentDateTimeUtc());
    component.set(QStringLiteral("DTSTAMP"), now);
    component.set(QStringLiteral("LAST-MODIFIED"), now);
    if (created) {
        component.set(QStringLiteral("CREATED"), now);
    }
    // Each change counts, as servers and other calendars expect.
    const int sequence = component.value(QStringLiteral("SEQUENCE")).toInt();
    component.set(QStringLiteral("SEQUENCE"), QString::number(created ? 0 : sequence + 1));
}
}

PimCalendar::PimCalendar(QObject *parent)
    : QObject(parent)
{
    m_later.setSingleShot(true);
    m_later.setInterval(120);
    connect(&m_later, &QTimer::timeout, this, &PimCalendar::bump);
}

PimCalendar::~PimCalendar()
{
    for (const Client &each : std::as_const(m_clients)) {
        if (each.view) {
            g_signal_handlers_disconnect_by_data(each.view, &m_later);
            g_object_unref(each.view);
        }
        if (each.client) {
            g_object_unref(each.client);
        }
    }
}

void PimCalendar::setKind(const QString &kind)
{
    if (kind != m_kind) {
        m_kind = kind;
        Q_EMIT kindChanged();
    }
}

void PimCalendar::bump()
{
    ++m_revision;
    Q_EMIT changed();
}

void PimCalendar::fail(const QString &message)
{
    m_error = message;
    Q_EMIT errorChanged();
    if (!message.isEmpty()) {
        qWarning("%s", qPrintable(message));
    }
}

ECalClient *PimCalendar::client(const QString &source)
{
    auto found = m_clients.find(source);
    if (found != m_clients.end()) {
        return found->client;
    }
    Client entry;
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        fail(Eds::error());
        m_clients.insert(source, entry);
        return nullptr;
    }
    const Eds::Api &eds = Eds::api();
    ESource *object = eds.e_source_registry_ref_source(registry, source.toUtf8().constData());
    if (object) {
        GError *failure = nullptr;
        EClient *opened = eds.e_cal_client_connect_sync(object, m_kind == QLatin1String("tasks") ? Eds::Tasks : Eds::Events, 5,
                                                         nullptr, &failure);
        g_object_unref(object);
        if (!opened) {
            fail(Eds::take(failure));
        } else {
            entry.client = reinterpret_cast<ECalClient *>(opened);
            eds.e_cal_client_set_default_timezone(entry.client, Eds::localZone());
            // Told of every change to it, wherever it was made.
            if (eds.e_cal_client_get_view_sync(entry.client, "#t", &entry.view, nullptr, &failure) && entry.view) {
                for (const char *signal : {"objects-added", "objects-modified", "objects-removed"}) {
                    g_signal_connect(entry.view, signal, G_CALLBACK(viewChanged), &m_later);
                }
                eds.e_cal_client_view_start(entry.view, &failure);
            }
            g_clear_error(&failure);
        }
    }
    m_clients.insert(source, entry);
    return entry.client;
}

void PimCalendar::refresh()
{
    for (const Client &each : std::as_const(m_clients)) {
        if (each.client) {
            GError *failure = nullptr;
            Eds::api().e_client_refresh_sync(reinterpret_cast<EClient *>(each.client), nullptr, &failure);
            g_clear_error(&failure);
        }
    }
    bump();
}

bool PimCalendar::isReadOnly(const QString &source)
{
    ECalClient *opened = client(source);
    return !opened || Eds::api().e_client_is_readonly(reinterpret_cast<EClient *>(opened));
}

QList<Component> PimCalendar::objects(ECalClient *opened, const QString &sexp)
{
    QList<Component> found;
    GSList *list = nullptr;
    GError *failure = nullptr;
    const Eds::Api &eds = Eds::api();
    if (!eds.e_cal_client_get_object_list_sync(opened, sexp.toUtf8().constData(), &list, nullptr, &failure)) {
        fail(Eds::take(failure));
        return found;
    }
    for (GSList *each = list; each; each = each->next) {
        found.append(Component::parse(Eds::fromUtf8Free(eds.i_cal_component_as_ical_string(static_cast<ICalComponent *>(each->data)))));
    }
    g_slist_free_full(list, g_object_unref);
    return found;
}

bool PimCalendar::create(ECalClient *opened, const Component &component, QString *uid)
{
    const Eds::Api &eds = Eds::api();
    ICalComponent *object = eds.i_cal_component_new_from_string(component.serialize().toUtf8().constData());
    if (!object) {
        fail(QStringLiteral("The event could not be read."));
        return false;
    }
    GError *failure = nullptr;
    eds.e_cal_client_add_timezone_sync(opened, Eds::localZone(), nullptr, &failure);
    g_clear_error(&failure);
    gchar *made = nullptr;
    const bool done = eds.e_cal_client_create_object_sync(opened, object, 0, &made, nullptr, &failure);
    g_object_unref(object);
    if (uid) {
        *uid = QString::fromUtf8(made);
    }
    g_free(made);
    fail(Eds::take(failure));
    return done;
}

bool PimCalendar::modify(ECalClient *opened, const Component &component, int scope)
{
    const Eds::Api &eds = Eds::api();
    ICalComponent *object = eds.i_cal_component_new_from_string(component.serialize().toUtf8().constData());
    if (!object) {
        fail(QStringLiteral("The event could not be read."));
        return false;
    }
    GError *failure = nullptr;
    eds.e_cal_client_add_timezone_sync(opened, Eds::localZone(), nullptr, &failure);
    g_clear_error(&failure);
    const bool done = eds.e_cal_client_modify_object_sync(opened, object, guint32(scope), 0, nullptr, &failure);
    g_object_unref(object);
    fail(Eds::take(failure));
    return done;
}

QVariantList PimCalendar::occurrences(const QDateTime &from, const QDateTime &to, const QStringList &sources)
{
    QVariantList all;
    const Eds::Api &eds = Eds::api();
    for (const QString &source : sources) {
        ECalClient *opened = client(source);
        if (!opened) {
            continue;
        }
        Occurrences occurrences;
        occurrences.source = source;
        const QString sexp = QStringLiteral("(occur-in-time-range? %1 %2)").arg(sexpTime(from), sexpTime(to));
        GSList *list = nullptr;
        GError *failure = nullptr;
        if (!eds.e_cal_client_get_object_list_sync(opened, sexp.toUtf8().constData(), &list, nullptr, &failure)) {
            fail(Eds::take(failure));
            continue;
        }
        // A repeating event comes as its master and its changed occurrences; laying out the
        // master gives them all, the changed ones as changed.
        QSet<QString> masters;
        for (GSList *each = list; each; each = each->next) {
            auto *object = static_cast<ICalComponent *>(each->data);
            const Component lines = Component::parse(Eds::fromUtf8Free(eds.i_cal_component_as_ical_string(object)));
            const QString uid = lines.value(QStringLiteral("UID"));
            const Property *recurrence = lines.find(QStringLiteral("RECURRENCE-ID"));
            if (recurrence) {
                const QVariantMap described = describe(lines);
                occurrences.changed.insert(changedKey(uid, ContentLines::readTime(*recurrence).toSecsSinceEpoch()), described);
                if (const Property *start = lines.find(QStringLiteral("DTSTART"))) {
                    occurrences.changed.insert(changedKey(uid, ContentLines::readTime(*start).toSecsSinceEpoch()) + QStringLiteral("|start"),
                                               described);
                }
            } else {
                masters.insert(uid);
                occurrences.masters.insert(uid, describe(lines));
            }
        }
        // A repeating event's changed occurrences come with it only when asked for by its uid.
        for (const QString &uid : std::as_const(masters)) {
            if (!occurrences.masters.value(uid).value(QStringLiteral("recurring")).toBool()) {
                continue;
            }
            for (const Component &lines : objects(opened, QStringLiteral("(uid? %1)").arg(sexpString(uid)))) {
                const Property *recurrence = lines.find(QStringLiteral("RECURRENCE-ID"));
                if (!recurrence) {
                    continue;
                }
                const QVariantMap described = describe(lines);
                occurrences.changed.insert(changedKey(uid, ContentLines::readTime(*recurrence).toSecsSinceEpoch()), described);
                if (const Property *start = lines.find(QStringLiteral("DTSTART"))) {
                    occurrences.changed.insert(changedKey(uid, ContentLines::readTime(*start).toSecsSinceEpoch()) + QStringLiteral("|start"),
                                               described);
                }
            }
        }
        for (GSList *each = list; each; each = each->next) {
            auto *object = static_cast<ICalComponent *>(each->data);
            ICalTime *recurrence = eds.i_cal_component_get_recurrenceid(object);
            const bool detached = recurrence && eds.i_cal_time_get_year(recurrence) > 0;
            if (recurrence) {
                g_object_unref(recurrence);
            }
            if (detached && masters.contains(QString::fromUtf8(eds.i_cal_component_get_uid(object)))) {
                continue;
            }
            eds.e_cal_client_generate_instances_for_object_sync(opened, object, time_t(from.toSecsSinceEpoch()),
                                                                time_t(to.toSecsSinceEpoch()), nullptr, addOccurrence,
                                                                &occurrences);
        }
        g_slist_free_full(list, g_object_unref);
        all.append(occurrences.found);
    }
    std::stable_sort(all.begin(), all.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("start")).toDateTime() < b.toMap().value(QStringLiteral("start")).toDateTime();
    });
    return all;
}

QVariantList PimCalendar::search(const QString &words, const QStringList &sources)
{
    QVariantList found;
    if (words.trimmed().isEmpty()) {
        return found;
    }
    const QString word = sexpString(words.trimmed());
    const QString sexp = QStringLiteral("(or (contains? \"summary\" %1) (contains? \"location\" %1) (contains? \"description\" %1))")
                             .arg(word);
    for (const QString &source : sources) {
        ECalClient *opened = client(source);
        if (!opened) {
            continue;
        }
        for (const Component &component : objects(opened, sexp)) {
            if (component.find(QStringLiteral("RECURRENCE-ID"))) {
                continue;
            }
            QVariantMap map = describe(component);
            bool allDay = false;
            const Property *start = component.find(QStringLiteral("DTSTART"));
            if (!start) {
                continue;
            }
            const QDateTime from = ContentLines::readTime(*start, &allDay);
            QDateTime to = from;
            if (const Property *end = component.find(QStringLiteral("DTEND"))) {
                to = ContentLines::readTime(*end);
            } else if (const Property *duration = component.find(QStringLiteral("DURATION"))) {
                to = from.addSecs(durationSeconds(duration->value));
            } else if (allDay) {
                to = from.addDays(1);
            }
            map[QStringLiteral("source")] = source;
            map[QStringLiteral("rid")] = map.value(QStringLiteral("recurring")).toBool()
                                         ? recurrenceId(from, allDay, map.value(QStringLiteral("startZone")).toString())
                                         : QString();
            map[QStringLiteral("key")] = source + QLatin1Char('|') + map.value(QStringLiteral("uid")).toString();
            map[QStringLiteral("start")] = from;
            map[QStringLiteral("end")] = to;
            map[QStringLiteral("allDay")] = allDay;
            found.append(map);
        }
    }
    std::stable_sort(found.begin(), found.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("start")).toDateTime() < b.toMap().value(QStringLiteral("start")).toDateTime();
    });
    return found;
}

namespace
{
// An event's words, times, repeating and alerts as the map gives them, onto its lines.
void applyEvent(Component &component, const QVariantMap &event, const QDateTime &start, const QDateTime &end, bool repeat)
{
    setText(component, QStringLiteral("SUMMARY"), event.value(QStringLiteral("title")).toString());
    setText(component, QStringLiteral("LOCATION"), event.value(QStringLiteral("location")).toString());
    setText(component, QStringLiteral("DESCRIPTION"), event.value(QStringLiteral("notes")).toString());
    component.set(QStringLiteral("URL"), event.value(QStringLiteral("url")).toString());
    const bool allDay = event.value(QStringLiteral("allDay")).toBool();
    component.remove(QStringLiteral("DTSTART"));
    component.remove(QStringLiteral("DTEND"));
    component.remove(QStringLiteral("DURATION"));
    if (allDay) {
        // A whole day ends at the start of the day after its last (DTEND is not in it).
        const QDate last = qMax(start.date(), end.date());
        component.add(ContentLines::dateProperty(QStringLiteral("DTSTART"), start.date()));
        component.add(ContentLines::dateProperty(QStringLiteral("DTEND"), last.addDays(1)));
        component.set(QStringLiteral("TRANSP"), QStringLiteral("TRANSPARENT"));
    } else {
        const QString zone = Eds::localZoneId();
        component.add(ContentLines::timeProperty(QStringLiteral("DTSTART"), start, zone));
        component.add(ContentLines::timeProperty(QStringLiteral("DTEND"), qMax(start, end), zone));
        component.set(QStringLiteral("TRANSP"), QStringLiteral("OPAQUE"));
    }
    if (repeat) {
        const QString rule = event.value(QStringLiteral("repeat")).toString();
        component.set(QStringLiteral("RRULE"), rule);
        if (rule.isEmpty()) {
            component.remove(QStringLiteral("EXDATE"));
            component.remove(QStringLiteral("RDATE"));
        }
    }
    if (event.contains(QStringLiteral("alarms"))) {
        removeAlarms(component);
        for (const QVariant &each : event.value(QStringLiteral("alarms")).toList()) {
            // Minutes before, as a number or as occurrences() gives them.
            const int minutes = each.typeId() == QMetaType::QVariantMap ? each.toMap().value(QStringLiteral("before")).toInt() : each.toInt();
            if (each.typeId() == QMetaType::QVariantMap && !each.toMap().contains(QStringLiteral("before"))) {
                continue;
            }
            Property trigger;
            trigger.name = QStringLiteral("TRIGGER");
            trigger.value = durationText(-qint64(minutes) * 60);
            component.children.append(alarm(event.value(QStringLiteral("title")).toString(), trigger));
        }
    }
}
}

QString PimCalendar::saveEvent(const QVariantMap &event)
{
    const QString source = event.value(QStringLiteral("source")).toString();
    ECalClient *opened = client(source);
    if (!opened) {
        return QString();
    }
    const QDateTime start = event.value(QStringLiteral("start")).toDateTime();
    const QDateTime end = event.value(QStringLiteral("end")).toDateTime();
    QString uid = event.value(QStringLiteral("uid")).toString();
    const QString scope = event.value(QStringLiteral("scope")).toString();
    const QString newSource = event.value(QStringLiteral("newSource")).toString();

    if (uid.isEmpty()) {
        Component component;
        component.kind = QStringLiteral("VEVENT");
        component.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
        stamp(component, true);
        applyEvent(component, event, start, end, true);
        QString made;
        if (!create(opened, component, &made)) {
            return QString();
        }
        return made.isEmpty() ? component.value(QStringLiteral("UID")) : made;
    }

    const QList<Component> all = objects(opened, QStringLiteral("(uid? %1)").arg(sexpString(uid)));
    const Component *masterFound = nullptr;
    for (const Component &each : all) {
        if (!each.find(QStringLiteral("RECURRENCE-ID"))) {
            masterFound = &each;
        }
    }
    if (!masterFound && !all.isEmpty()) {
        masterFound = &all.first();
    }
    if (!masterFound) {
        fail(QStringLiteral("The event is no longer there."));
        return QString();
    }
    Component master = *masterFound;
    const bool recurring = master.find(QStringLiteral("RRULE")) || master.find(QStringLiteral("RDATE"));
    const QString rid = event.value(QStringLiteral("rid")).toString();
    bool masterAllDay = false;
    const Property *masterStartProperty = master.find(QStringLiteral("DTSTART"));
    const QDateTime masterStart = masterStartProperty ? ContentLines::readTime(*masterStartProperty, &masterAllDay) : start;
    const QString masterZone = !masterStartProperty || masterAllDay ? QString()
                             : masterStartProperty->value.endsWith(QLatin1Char('Z')) ? QStringLiteral("Z")
                                                                                     : masterStartProperty->param(QStringLiteral("TZID"));
    // Where the occurrence was in the series before it was changed.
    const QDateTime original = rid.isEmpty() ? event.value(QStringLiteral("originalStart")).toDateTime() : ridTime(rid, masterZone);

    if (recurring && scope == QLatin1String("this") && !rid.isEmpty()) {
        // This occurrence alone: a changed copy of it, standing for it in the series.
        Component occurrence = master;
        for (const Component &each : all) {
            if (each.value(QStringLiteral("RECURRENCE-ID")) == rid) {
                occurrence = each;
            }
        }
        occurrence.remove(QStringLiteral("RRULE"));
        occurrence.remove(QStringLiteral("RDATE"));
        occurrence.remove(QStringLiteral("EXDATE"));
        occurrence.remove(QStringLiteral("RECURRENCE-ID"));
        Property id;
        id.name = QStringLiteral("RECURRENCE-ID");
        id.value = rid;
        if (masterAllDay) {
            id.params.append({QStringLiteral("VALUE"), QStringLiteral("DATE")});
        } else if (!masterZone.isEmpty() && masterZone != QLatin1String("Z")) {
            id.params.append({QStringLiteral("TZID"), masterZone});
        }
        occurrence.add(id);
        stamp(occurrence, false);
        applyEvent(occurrence, event, start, end, false);
        return modify(opened, occurrence, Eds::This) ? uid : QString();
    }

    if (recurring && scope == QLatin1String("future") && original.isValid() && original > masterStart) {
        // This and the ones after: the series ends before this occurrence, and a new one
        // starts with it.
        Component ending = master;
        QStringList parts;
        for (const QString &part : ending.value(QStringLiteral("RRULE")).split(QLatin1Char(';'), Qt::SkipEmptyParts)) {
            const QString key = part.section(QLatin1Char('='), 0, 0).toUpper();
            if (key != QLatin1String("COUNT") && key != QLatin1String("UNTIL")) {
                parts.append(part);
            }
        }
        parts.append(QStringLiteral("UNTIL=")
                     + (masterAllDay ? original.date().addDays(-1).toString(QStringLiteral("yyyyMMdd"))
                                     : ContentLines::utcStamp(original.addSecs(-1))));
        ending.set(QStringLiteral("RRULE"), parts.join(QLatin1Char(';')));
        stamp(ending, false);
        if (!modify(opened, ending, Eds::All)) {
            return QString();
        }
        Component following = master;
        following.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
        following.remove(QStringLiteral("EXDATE"));
        stamp(following, true);
        applyEvent(following, event, start, end, true);
        QString made;
        ECalClient *target = newSource.isEmpty() || newSource == source ? opened : client(newSource);
        return target && create(target, following, &made) ? made : QString();
    }

    // Every occurrence (or the event, if it does not repeat): a repeating event's times move
    // by as much as this occurrence's moved.
    QDateTime newStart = start;
    QDateTime newEnd = end;
    if (recurring && original.isValid()) {
        const qint64 moved = original.secsTo(start);
        newStart = masterStart.addSecs(moved);
        newEnd = newStart.addSecs(start.secsTo(end));
        if (event.value(QStringLiteral("allDay")).toBool()) {
            newStart = QDateTime(masterStart.date().addDays(original.date().daysTo(start.date())), QTime(0, 0));
            newEnd = newStart.addDays(start.date().daysTo(end.date()));
        }
    }
    stamp(master, false);
    applyEvent(master, event, newStart, newEnd, true);
    if (!newSource.isEmpty() && newSource != source) {
        // To another calendar: made there with its changed occurrences, then taken out here.
        ECalClient *target = client(newSource);
        if (!target || !create(target, master)) {
            return QString();
        }
        for (const Component &each : all) {
            if (each.find(QStringLiteral("RECURRENCE-ID"))) {
                modify(target, each, Eds::This);
            }
        }
        removeEvent(source, uid, QString(), QStringLiteral("all"));
        return uid;
    }
    return modify(opened, master, Eds::All) ? uid : QString();
}

bool PimCalendar::removeEvent(const QString &source, const QString &uid, const QString &rid, const QString &scope)
{
    ECalClient *opened = client(source);
    if (!opened) {
        return false;
    }
    const int mod = rid.isEmpty() || scope == QLatin1String("all") ? Eds::All
                  : scope == QLatin1String("future")                ? Eds::ThisAndFuture
                                                                    : Eds::This;
    GError *failure = nullptr;
    const bool done = Eds::api().e_cal_client_remove_object_sync(opened, uid.toUtf8().constData(),
                                                                 mod == Eds::All ? nullptr : rid.toUtf8().constData(), guint32(mod),
                                                                 0, nullptr, &failure);
    fail(Eds::take(failure));
    return done;
}

// ---- reminders ----------------------------------------------------------------------

QVariantList PimCalendar::tasks(const QStringList &sources)
{
    QVariantList found;
    for (const QString &source : sources) {
        ECalClient *opened = client(source);
        if (!opened) {
            continue;
        }
        for (const Component &component : objects(opened, QStringLiteral("#t"))) {
            if (component.kind != QLatin1String("VTODO") || component.find(QStringLiteral("RECURRENCE-ID"))) {
                continue;
            }
            QVariantMap map;
            map[QStringLiteral("source")] = source;
            map[QStringLiteral("uid")] = component.value(QStringLiteral("UID"));
            map[QStringLiteral("title")] = text(component, QStringLiteral("SUMMARY"));
            map[QStringLiteral("notes")] = text(component, QStringLiteral("DESCRIPTION"));
            map[QStringLiteral("url")] = component.value(QStringLiteral("URL"));
            bool allDay = false;
            const Property *due = component.find(QStringLiteral("DUE"));
            if (!due) {
                due = component.find(QStringLiteral("DTSTART"));
            }
            map[QStringLiteral("due")] = due ? ContentLines::readTime(*due, &allDay) : QDateTime();
            map[QStringLiteral("dueAllDay")] = allDay;
            const QString status = component.value(QStringLiteral("STATUS")).toUpper();
            const Property *completed = component.find(QStringLiteral("COMPLETED"));
            map[QStringLiteral("completed")] = status == QLatin1String("COMPLETED") || completed;
            map[QStringLiteral("completedAt")] = completed ? ContentLines::readTime(*completed) : QDateTime();
            map[QStringLiteral("priority")] = component.value(QStringLiteral("PRIORITY")).toInt();
            map[QStringLiteral("flagged")] = component.value(QStringLiteral("X-WAVEOS-FLAGGED")).compare(QLatin1String("TRUE"), Qt::CaseInsensitive) == 0;
            QString parent;
            for (const Property *related : component.all(QStringLiteral("RELATED-TO"))) {
                const QString type = related->param(QStringLiteral("RELTYPE")).toUpper();
                if (type.isEmpty() || type == QLatin1String("PARENT")) {
                    parent = related->value;
                }
            }
            map[QStringLiteral("parent")] = parent;
            const Property *created = component.find(QStringLiteral("CREATED"));
            map[QStringLiteral("created")] = created ? ContentLines::readTime(*created) : QDateTime();
            map[QStringLiteral("repeat")] = component.value(QStringLiteral("RRULE"));
            found.append(map);
        }
    }
    return found;
}

namespace
{
void applyTask(Component &component, const QVariantMap &task)
{
    const auto has = [&](const char *key) {
        return task.contains(QString::fromLatin1(key));
    };
    if (has("title")) {
        setText(component, QStringLiteral("SUMMARY"), task.value(QStringLiteral("title")).toString());
    }
    if (has("notes")) {
        setText(component, QStringLiteral("DESCRIPTION"), task.value(QStringLiteral("notes")).toString());
    }
    if (has("url")) {
        component.set(QStringLiteral("URL"), task.value(QStringLiteral("url")).toString());
    }
    if (has("priority")) {
        const int priority = task.value(QStringLiteral("priority")).toInt();
        component.set(QStringLiteral("PRIORITY"), priority > 0 ? QString::number(priority) : QString());
    }
    if (has("flagged")) {
        component.set(QStringLiteral("X-WAVEOS-FLAGGED"), task.value(QStringLiteral("flagged")).toBool() ? QStringLiteral("TRUE") : QString());
    }
    if (has("parent")) {
        component.remove(QStringLiteral("RELATED-TO"));
        const QString parent = task.value(QStringLiteral("parent")).toString();
        if (!parent.isEmpty()) {
            component.set(QStringLiteral("RELATED-TO"), parent, {{QStringLiteral("RELTYPE"), QStringLiteral("PARENT")}});
        }
    }
    if (has("repeat")) {
        component.set(QStringLiteral("RRULE"), task.value(QStringLiteral("repeat")).toString());
    }
    if (has("due")) {
        const QDateTime due = task.value(QStringLiteral("due")).toDateTime();
        const bool allDay = task.value(QStringLiteral("dueAllDay")).toBool();
        component.remove(QStringLiteral("DUE"));
        component.remove(QStringLiteral("DTSTART"));
        removeAlarms(component);
        if (due.isValid()) {
            component.add(allDay ? ContentLines::dateProperty(QStringLiteral("DUE"), due.date())
                                 : ContentLines::timeProperty(QStringLiteral("DUE"), due, Eds::localZoneId()));
            // Reminders tells of a reminder when it is due; one due on a day, at 9 in the
            // morning of it, as Reminders' all-day notification does.
            const QDateTime when = allDay ? QDateTime(due.date(), QTime(9, 0)) : due;
            Property trigger;
            trigger.name = QStringLiteral("TRIGGER");
            trigger.params.append({QStringLiteral("VALUE"), QStringLiteral("DATE-TIME")});
            trigger.value = ContentLines::utcStamp(when);
            component.children.append(alarm(text(component, QStringLiteral("SUMMARY")), trigger));
        }
    }
}

void setCompleted(Component &component, bool completed)
{
    if (completed) {
        component.set(QStringLiteral("STATUS"), QStringLiteral("COMPLETED"));
        component.set(QStringLiteral("COMPLETED"), ContentLines::utcStamp(QDateTime::currentDateTimeUtc()));
        component.set(QStringLiteral("PERCENT-COMPLETE"), QStringLiteral("100"));
    } else {
        component.set(QStringLiteral("STATUS"), QStringLiteral("NEEDS-ACTION"));
        component.remove(QStringLiteral("COMPLETED"));
        component.remove(QStringLiteral("PERCENT-COMPLETE"));
    }
}
}

QString PimCalendar::saveTask(const QVariantMap &task)
{
    const QString source = task.value(QStringLiteral("source")).toString();
    ECalClient *opened = client(source);
    if (!opened) {
        return QString();
    }
    const QString uid = task.value(QStringLiteral("uid")).toString();
    const QString newSource = task.value(QStringLiteral("newSource")).toString();
    if (uid.isEmpty()) {
        Component component;
        component.kind = QStringLiteral("VTODO");
        component.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
        component.set(QStringLiteral("STATUS"), QStringLiteral("NEEDS-ACTION"));
        stamp(component, true);
        applyTask(component, task);
        QString made;
        if (!create(opened, component, &made)) {
            return QString();
        }
        return made.isEmpty() ? component.value(QStringLiteral("UID")) : made;
    }
    const QList<Component> all = objects(opened, QStringLiteral("(uid? %1)").arg(sexpString(uid)));
    if (all.isEmpty()) {
        fail(QStringLiteral("The reminder is no longer there."));
        return QString();
    }
    Component component = all.first();
    stamp(component, false);
    applyTask(component, task);
    if (!newSource.isEmpty() && newSource != source) {
        // To another list: its subtasks go with it.
        ECalClient *target = client(newSource);
        if (!target || !create(target, component)) {
            return QString();
        }
        const QString children = QStringLiteral("#t");
        for (Component child : objects(opened, children)) {
            bool mine = false;
            for (const Property *related : child.all(QStringLiteral("RELATED-TO"))) {
                mine = mine || related->value == uid;
            }
            if (mine) {
                create(target, child);
                removeEvent(source, child.value(QStringLiteral("UID")), QString(), QStringLiteral("all"));
            }
        }
        removeEvent(source, uid, QString(), QStringLiteral("all"));
        return uid;
    }
    return modify(opened, component, Eds::All) ? uid : QString();
}

bool PimCalendar::removeTask(const QString &source, const QString &uid)
{
    ECalClient *opened = client(source);
    if (!opened) {
        return false;
    }
    // Its subtasks go with it, as in Reminders.
    for (const Component &child : objects(opened, QStringLiteral("#t"))) {
        for (const Property *related : child.all(QStringLiteral("RELATED-TO"))) {
            if (related->value == uid) {
                removeEvent(source, child.value(QStringLiteral("UID")), QString(), QStringLiteral("all"));
                break;
            }
        }
    }
    return removeEvent(source, uid, QString(), QStringLiteral("all"));
}

bool PimCalendar::setTaskCompleted(const QString &source, const QString &uid, bool completed)
{
    ECalClient *opened = client(source);
    if (!opened) {
        return false;
    }
    const QList<Component> all = objects(opened, QStringLiteral("(uid? %1)").arg(sexpString(uid)));
    if (all.isEmpty()) {
        return false;
    }
    Component component = all.first();
    const QString rule = component.value(QStringLiteral("RRULE"));
    const Property *dueProperty = component.find(QStringLiteral("DUE"));
    if (completed && !rule.isEmpty() && dueProperty) {
        // A repeating reminder: this time is kept as done, and the reminder comes back for
        // the next, as Reminders does.
        bool allDay = false;
        const QDateTime due = ContentLines::readTime(*dueProperty, &allDay);
        Component done = component;
        done.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
        done.remove(QStringLiteral("RRULE"));
        removeAlarms(done);
        stamp(done, true);
        setCompleted(done, true);
        if (!create(opened, done)) {
            return false;
        }
        QDateTime next = nextOccurrence(rule, due);
        while (next.isValid() && next < QDateTime::currentDateTime() && !allDay) {
            next = nextOccurrence(rule, next);
        }
        stamp(component, false);
        applyTask(component, {{QStringLiteral("due"), next}, {QStringLiteral("dueAllDay"), allDay}});
        return modify(opened, component, Eds::All);
    }
    stamp(component, false);
    setCompleted(component, completed);
    if (completed) {
        removeAlarms(component);
    }
    return modify(opened, component, Eds::All);
}

int PimCalendar::importFile(const QString &path, const QString &source)
{
    QFile file(path);
    ECalClient *opened = client(source);
    if (!opened || !file.open(QIODevice::ReadOnly)) {
        return 0;
    }
    const QString wanted = m_kind == QLatin1String("tasks") ? QStringLiteral("VTODO") : QStringLiteral("VEVENT");
    int count = 0;
    for (const Component &calendar : Component::parseAll(QString::fromUtf8(file.readAll()))) {
        const QList<Component> inside = calendar.kind == QLatin1String("VCALENDAR") ? calendar.children : QList<Component>{calendar};
        for (const Component &child : inside) {
            if (child.kind != wanted) {
                continue;
            }
            Component copy = child;
            if (copy.value(QStringLiteral("UID")).isEmpty()) {
                copy.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
            }
            // One already there with the same UID is changed instead.
            if (create(opened, copy) || modify(opened, copy, Eds::All)) {
                ++count;
            }
        }
    }
    bump();
    return count;
}

bool PimCalendar::exportFile(const QString &source, const QString &path)
{
    ECalClient *opened = client(source);
    if (!opened) {
        return false;
    }
    QString text = QStringLiteral("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//WaveOS//Calendar//EN\r\n");
    for (const Component &component : objects(opened, QStringLiteral("#t"))) {
        text += component.serialize();
    }
    text += QStringLiteral("END:VCALENDAR\r\n");
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    file.write(text.toUtf8());
    return true;
}

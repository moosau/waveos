#pragma once

#include <QDateTime>
#include <QList>
#include <QPair>
#include <QString>
#include <QStringList>
#include <QTimeZone>

// iCalendar (RFC 5545) and vCard (RFC 6350) are both written as "content lines":
// NAME;PARAM=value:value, folded at 75 octets, in BEGIN:/END: blocks. Events, reminders
// and contacts are read and changed here as such lines, so that whatever a line says that
// WaveOS's apps do not show (another program's properties, a server's) is kept as it was.
namespace ContentLines
{
struct Property {
    // A vCard's group ("item1" of item1.TEL), as contact cards write labels.
    QString group;
    QString name;
    QList<QPair<QString, QString>> params;
    QString value;

    QString param(const QString &key) const;
    // Every value of a parameter (TYPE=HOME,VOICE and TYPE=HOME;TYPE=VOICE alike), upper case.
    QStringList paramValues(const QString &key) const;
    void setParam(const QString &key, const QString &value);
    void removeParam(const QString &key);
    QString line() const;
};

struct Component {
    QString kind;
    QList<Property> properties;
    QList<Component> children;

    // The first component in the text (BEGIN:<kind> ... END:<kind>), or one with no kind.
    static Component parse(const QString &text);
    // Every component at the top level of the text: a file of many vCards.
    static QList<Component> parseAll(const QString &text);
    QString serialize() const;

    bool isNull() const { return kind.isEmpty(); }
    const Property *find(const QString &name) const;
    Property *find(const QString &name);
    QList<const Property *> all(const QString &name) const;
    QString value(const QString &name) const;
    // Sets the property's value (the first of that name, or a new one), or takes every
    // property of that name away when the value is empty.
    void set(const QString &name, const QString &value, const QList<QPair<QString, QString>> &params = {});
    void remove(const QString &name);
    void add(const Property &property) { properties.append(property); }
};

// Text values: backslash, comma, semicolon and newline escaped.
QString escape(const QString &text);
QString unescape(const QString &text);
// A structured value split at its unescaped semicolons (N, ADR), each part unescaped.
QStringList splitStructured(const QString &value, QChar separator = QLatin1Char(';'));
QString joinStructured(const QStringList &parts, QChar separator = QLatin1Char(';'));

// A DATE or DATE-TIME property's moment, in the zone it names (TZID, or Z for UTC, or the
// computer's for a floating time); *isDate says whether it is a whole day.
QDateTime readTime(const Property &property, bool *isDate = nullptr);
QDate readDate(const QString &value);
// A property for a whole day (VALUE=DATE) or a moment in the computer's zone (TZID).
Property dateProperty(const QString &name, const QDate &date);
Property timeProperty(const QString &name, const QDateTime &moment, const QString &tzid);
// A moment as UTC (yyyyMMddTHHmmssZ).
QString utcStamp(const QDateTime &moment);
// The zone a TZID names, where Qt knows it (it may carry libical's prefix).
QTimeZone zoneFor(const QString &tzid);
}

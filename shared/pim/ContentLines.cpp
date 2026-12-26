#include "ContentLines.h"

#include <QRegularExpression>
#include <QTimeZone>

namespace ContentLines
{
namespace
{
// The lines of the text unfolded: a line starting with a space or tab continues the one
// before it.
QStringList unfold(const QString &text)
{
    QStringList lines;
    const QStringList raw = text.split(QRegularExpression(QStringLiteral("\r\n|\n|\r")));
    for (const QString &line : raw) {
        if ((line.startsWith(QLatin1Char(' ')) || line.startsWith(QLatin1Char('\t'))) && !lines.isEmpty()) {
            lines.last() += line.mid(1);
        } else if (!line.isEmpty()) {
            lines.append(line);
        }
    }
    return lines;
}

// A line folded at 75 octets, not inside a character of more than one.
QString fold(const QString &line)
{
    const QByteArray bytes = line.toUtf8();
    if (bytes.size() <= 75) {
        return line + QStringLiteral("\r\n");
    }
    QString out;
    int start = 0;
    int limit = 75;
    while (start < bytes.size()) {
        int end = qMin(start + limit, int(bytes.size()));
        while (end < bytes.size() && end > start && (uchar(bytes.at(end)) & 0xC0) == 0x80) {
            --end;
        }
        if (start > 0) {
            out += QLatin1Char(' ');
        }
        out += QString::fromUtf8(bytes.mid(start, end - start)) + QStringLiteral("\r\n");
        start = end;
        limit = 74;
    }
    return out;
}

// Splits at a separator not inside double quotes.
QStringList splitOutsideQuotes(const QString &text, QChar separator)
{
    QStringList parts;
    QString current;
    bool quoted = false;
    for (const QChar c : text) {
        if (c == QLatin1Char('"')) {
            quoted = !quoted;
            current += c;
        } else if (c == separator && !quoted) {
            parts.append(current);
            current.clear();
        } else {
            current += c;
        }
    }
    parts.append(current);
    return parts;
}

Property parseLine(const QString &line)
{
    Property property;
    // The name and parameters end at the first colon outside quotes.
    int colon = -1;
    bool quoted = false;
    for (int i = 0; i < line.size(); ++i) {
        if (line.at(i) == QLatin1Char('"')) {
            quoted = !quoted;
        } else if (line.at(i) == QLatin1Char(':') && !quoted) {
            colon = i;
            break;
        }
    }
    const QString head = colon < 0 ? line : line.left(colon);
    property.value = colon < 0 ? QString() : line.mid(colon + 1);
    const QStringList parts = splitOutsideQuotes(head, QLatin1Char(';'));
    QString name = parts.value(0);
    const int dot = name.indexOf(QLatin1Char('.'));
    if (dot > 0) {
        property.group = name.left(dot);
        name = name.mid(dot + 1);
    }
    property.name = name.toUpper();
    for (int i = 1; i < parts.size(); ++i) {
        const int equals = parts.at(i).indexOf(QLatin1Char('='));
        QString key = equals < 0 ? QStringLiteral("TYPE") : parts.at(i).left(equals).toUpper();
        QString value = equals < 0 ? parts.at(i) : parts.at(i).mid(equals + 1);
        if (value.startsWith(QLatin1Char('"')) && value.endsWith(QLatin1Char('"')) && value.size() >= 2) {
            value = value.mid(1, value.size() - 2);
        }
        property.params.append({key, value});
    }
    return property;
}
}

QString Property::param(const QString &key) const
{
    for (const auto &each : params) {
        if (each.first.compare(key, Qt::CaseInsensitive) == 0) {
            return each.second;
        }
    }
    return QString();
}

QStringList Property::paramValues(const QString &key) const
{
    QStringList values;
    for (const auto &each : params) {
        if (each.first.compare(key, Qt::CaseInsensitive) == 0) {
            for (const QString &value : each.second.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
                values.append(value.trimmed().toUpper());
            }
        }
    }
    return values;
}

void Property::setParam(const QString &key, const QString &value)
{
    removeParam(key);
    if (!value.isEmpty()) {
        params.append({key, value});
    }
}

void Property::removeParam(const QString &key)
{
    for (int i = params.size() - 1; i >= 0; --i) {
        if (params.at(i).first.compare(key, Qt::CaseInsensitive) == 0) {
            params.removeAt(i);
        }
    }
}

QString Property::line() const
{
    QString text = group.isEmpty() ? name : group + QLatin1Char('.') + name;
    for (const auto &each : params) {
        QString value = each.second;
        if (value.contains(QLatin1Char(':')) || value.contains(QLatin1Char(';')) || value.contains(QLatin1Char(','))) {
            // A list of types stays unquoted; anything else with those characters is quoted.
            if (!(each.first == QLatin1String("TYPE") && !value.contains(QLatin1Char(':')) && !value.contains(QLatin1Char(';')))) {
                value = QLatin1Char('"') + value + QLatin1Char('"');
            }
        }
        text += QLatin1Char(';') + each.first + QLatin1Char('=') + value;
    }
    return text + QLatin1Char(':') + value;
}

QList<Component> Component::parseAll(const QString &text)
{
    QList<Component> found;
    QList<Component> stack;
    for (const QString &line : unfold(text)) {
        const Property property = parseLine(line);
        if (property.name == QLatin1String("BEGIN")) {
            Component component;
            component.kind = property.value.trimmed().toUpper();
            stack.append(component);
        } else if (property.name == QLatin1String("END")) {
            if (stack.isEmpty()) {
                continue;
            }
            Component done = stack.takeLast();
            if (stack.isEmpty()) {
                found.append(done);
            } else {
                stack.last().children.append(done);
            }
        } else if (!stack.isEmpty()) {
            stack.last().properties.append(property);
        }
    }
    // A component left open at the end of the text is taken as it is.
    while (!stack.isEmpty()) {
        Component done = stack.takeLast();
        if (stack.isEmpty()) {
            found.append(done);
        } else {
            stack.last().children.append(done);
        }
    }
    return found;
}

Component Component::parse(const QString &text)
{
    const QList<Component> all = parseAll(text);
    return all.isEmpty() ? Component() : all.first();
}

QString Component::serialize() const
{
    QString text = fold(QStringLiteral("BEGIN:") + kind);
    for (const Property &property : properties) {
        text += fold(property.line());
    }
    for (const Component &child : children) {
        text += child.serialize();
    }
    text += fold(QStringLiteral("END:") + kind);
    return text;
}

const Property *Component::find(const QString &name) const
{
    for (const Property &property : properties) {
        if (property.name == name) {
            return &property;
        }
    }
    return nullptr;
}

Property *Component::find(const QString &name)
{
    for (Property &property : properties) {
        if (property.name == name) {
            return &property;
        }
    }
    return nullptr;
}

QList<const Property *> Component::all(const QString &name) const
{
    QList<const Property *> found;
    for (const Property &property : properties) {
        if (property.name == name) {
            found.append(&property);
        }
    }
    return found;
}

QString Component::value(const QString &name) const
{
    const Property *property = find(name);
    return property ? property->value : QString();
}

void Component::set(const QString &name, const QString &value, const QList<QPair<QString, QString>> &params)
{
    if (value.isEmpty()) {
        remove(name);
        return;
    }
    Property *property = find(name);
    if (!property) {
        properties.append(Property());
        property = &properties.last();
        property->name = name;
    }
    property->value = value;
    property->params = params;
    // Only the first stays.
    bool first = true;
    for (int i = 0; i < properties.size(); ++i) {
        if (properties.at(i).name == name) {
            if (!first) {
                properties.removeAt(i--);
            }
            first = false;
        }
    }
}

void Component::remove(const QString &name)
{
    for (int i = properties.size() - 1; i >= 0; --i) {
        if (properties.at(i).name == name) {
            properties.removeAt(i);
        }
    }
}

QString escape(const QString &text)
{
    QString out;
    out.reserve(text.size());
    for (const QChar c : text) {
        if (c == QLatin1Char('\\')) {
            out += QStringLiteral("\\\\");
        } else if (c == QLatin1Char(',')) {
            out += QStringLiteral("\\,");
        } else if (c == QLatin1Char(';')) {
            out += QStringLiteral("\\;");
        } else if (c == QLatin1Char('\n')) {
            out += QStringLiteral("\\n");
        } else if (c != QLatin1Char('\r')) {
            out += c;
        }
    }
    return out;
}

QString unescape(const QString &text)
{
    QString out;
    out.reserve(text.size());
    for (int i = 0; i < text.size(); ++i) {
        const QChar c = text.at(i);
        if (c == QLatin1Char('\\') && i + 1 < text.size()) {
            const QChar next = text.at(++i);
            out += next == QLatin1Char('n') || next == QLatin1Char('N') ? QChar(QLatin1Char('\n')) : next;
        } else {
            out += c;
        }
    }
    return out;
}

QStringList splitStructured(const QString &value, QChar separator)
{
    QStringList parts;
    QString current;
    for (int i = 0; i < value.size(); ++i) {
        const QChar c = value.at(i);
        if (c == QLatin1Char('\\') && i + 1 < value.size()) {
            current += c;
            current += value.at(++i);
        } else if (c == separator) {
            parts.append(unescape(current));
            current.clear();
        } else {
            current += c;
        }
    }
    parts.append(unescape(current));
    return parts;
}

QString joinStructured(const QStringList &parts, QChar separator)
{
    QStringList escaped;
    for (const QString &part : parts) {
        escaped.append(escape(part));
    }
    return escaped.join(separator);
}

QTimeZone zoneFor(const QString &tzid)
{
    if (tzid.isEmpty()) {
        return QTimeZone::systemTimeZone();
    }
    QString id = tzid;
    // libical's own names: /freeassociation.sourceforge.net/Europe/London, or with
    // Tzfile/ before the zone.
    const int marker = id.indexOf(QLatin1String("sourceforge.net/"));
    if (marker >= 0) {
        id = id.mid(marker + 16);
        if (id.startsWith(QLatin1String("Tzfile/"))) {
            id = id.mid(7);
        }
    }
    QTimeZone zone(id.toUtf8());
    if (!zone.isValid()) {
        // The last two parts (Region/City) of a longer name.
        const QStringList parts = id.split(QLatin1Char('/'), Qt::SkipEmptyParts);
        if (parts.size() >= 2) {
            zone = QTimeZone((parts.at(parts.size() - 2) + QLatin1Char('/') + parts.last()).toUtf8());
        }
    }
    return zone.isValid() ? zone : QTimeZone::systemTimeZone();
}

QDate readDate(const QString &value)
{
    QString digits = value.trimmed();
    digits.remove(QLatin1Char('-'));
    if (digits.size() >= 8) {
        return QDate(digits.left(4).toInt(), digits.mid(4, 2).toInt(), digits.mid(6, 2).toInt());
    }
    // A birthday with no year (--0504).
    if (value.startsWith(QLatin1String("--")) && digits.size() == 4) {
        return QDate(1604, digits.left(2).toInt(), digits.mid(2, 2).toInt());
    }
    return QDate();
}

QDateTime readTime(const Property &property, bool *isDate)
{
    const QString value = property.value.trimmed();
    const bool date = property.param(QStringLiteral("VALUE")).compare(QLatin1String("DATE"), Qt::CaseInsensitive) == 0
                   || !value.contains(QLatin1Char('T'));
    if (isDate) {
        *isDate = date;
    }
    const QDate day = readDate(value.left(value.indexOf(QLatin1Char('T')) < 0 ? value.size() : value.indexOf(QLatin1Char('T'))));
    if (date) {
        return QDateTime(day, QTime(0, 0));
    }
    QString clock = value.mid(value.indexOf(QLatin1Char('T')) + 1);
    const bool utc = clock.endsWith(QLatin1Char('Z'));
    clock.remove(QLatin1Char('Z'));
    clock.remove(QLatin1Char(':'));
    const QTime time(clock.left(2).toInt(), clock.mid(2, 2).toInt(), clock.mid(4, 2).toInt());
    if (utc) {
        return QDateTime(day, time, QTimeZone::UTC).toLocalTime();
    }
    const QString tzid = property.param(QStringLiteral("TZID"));
    return QDateTime(day, time, zoneFor(tzid)).toLocalTime();
}

Property dateProperty(const QString &name, const QDate &date)
{
    Property property;
    property.name = name;
    property.params.append({QStringLiteral("VALUE"), QStringLiteral("DATE")});
    property.value = date.toString(QStringLiteral("yyyyMMdd"));
    return property;
}

Property timeProperty(const QString &name, const QDateTime &moment, const QString &tzid)
{
    Property property;
    property.name = name;
    if (tzid.isEmpty() || tzid == QLatin1String("UTC")) {
        property.value = utcStamp(moment);
        return property;
    }
    const QDateTime there = moment.toTimeZone(zoneFor(tzid));
    property.params.append({QStringLiteral("TZID"), tzid});
    property.value = there.toString(QStringLiteral("yyyyMMdd'T'HHmmss"));
    return property;
}

QString utcStamp(const QDateTime &moment)
{
    return moment.toUTC().toString(QStringLiteral("yyyyMMdd'T'HHmmss'Z'"));
}
}

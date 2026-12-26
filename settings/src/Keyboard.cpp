#include "Keyboard.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QCollator>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QFile>
#include <QRegularExpression>
#include <QVariantMap>

#include <algorithm>

namespace
{
// The list of layouts and their variants that comes with the keyboard data.
const QString catalog = QStringLiteral("/usr/share/X11/xkb/rules/evdev.lst");
// What the system starts with when an account has chosen nothing.
const QString systemDefault = QStringLiteral("/etc/default/keyboard");
const QString settingsFile = QStringLiteral("kxkbrc");
const QString settingsGroup = QStringLiteral("Layout");

QString key(const QString &layout, const QString &variant)
{
    return variant.isEmpty() ? layout : layout + QLatin1Char('(') + variant + QLatin1Char(')');
}
}

Keyboard::Keyboard(QObject *parent)
    : QObject(parent)
{
    // "! layout" lines are "  us  English (US)"; "! variant" lines are
    // "  intl  us: English (US, intl., with dead keys)".
    QFile file(catalog);
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        static const QRegularExpression layoutLine(QStringLiteral("^\\s+(\\S+)\\s+(.+)$"));
        static const QRegularExpression variantLine(QStringLiteral("^\\s+(\\S+)\\s+(\\S+):\\s+(.+)$"));
        QString section;
        const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
        for (const QString &raw : lines) {
            if (raw.startsWith(QLatin1Char('!'))) {
                section = raw.mid(1).trimmed();
                continue;
            }
            if (section == QLatin1String("layout")) {
                const auto match = layoutLine.match(raw);
                if (match.hasMatch()) {
                    m_names.insert(match.captured(1), match.captured(2).trimmed());
                    m_available.append(QVariantMap{{QStringLiteral("layout"), match.captured(1)}, {QStringLiteral("variant"), QString()}, {QStringLiteral("name"), match.captured(2).trimmed()}});
                }
            } else if (section == QLatin1String("variant")) {
                const auto match = variantLine.match(raw);
                if (match.hasMatch()) {
                    m_names.insert(key(match.captured(2), match.captured(1)), match.captured(3).trimmed());
                    m_available.append(QVariantMap{{QStringLiteral("layout"), match.captured(2)}, {QStringLiteral("variant"), match.captured(1)}, {QStringLiteral("name"), match.captured(3).trimmed()}});
                }
            }
        }
    }
    QCollator collator;
    std::sort(m_available.begin(), m_available.end(), [&collator](const QVariant &a, const QVariant &b) {
        return collator.compare(a.toMap().value(QStringLiteral("name")).toString(), b.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
    read();
}

QString Keyboard::nameOf(const QString &layout, const QString &variant) const
{
    return m_names.value(key(layout, variant), key(layout, variant));
}

void Keyboard::read()
{
    m_layouts.clear();
    KSharedConfigPtr config = KSharedConfig::openConfig(settingsFile);
    config->reparseConfiguration();
    const KConfigGroup group = config->group(settingsGroup);
    if (group.readEntry("Use", false)) {
        const QStringList layouts = group.readEntry("LayoutList", QString()).split(QLatin1Char(','), Qt::SkipEmptyParts);
        const QStringList variants = group.readEntry("VariantList", QString()).split(QLatin1Char(','));
        for (int i = 0; i < layouts.size(); ++i) {
            m_layouts.append({layouts.at(i).trimmed(), variants.value(i).trimmed()});
        }
    }
    if (m_layouts.isEmpty()) {
        // Nothing chosen here: what the system was installed with.
        QFile file(systemDefault);
        QString layout = QStringLiteral("us");
        QString variant;
        if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            static const QRegularExpression assignment(QStringLiteral("^(XKBLAYOUT|XKBVARIANT)=\"?([^\"]*)\"?"));
            const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
            for (const QString &line : lines) {
                const auto match = assignment.match(line.trimmed());
                if (match.hasMatch() && match.captured(1) == QLatin1String("XKBLAYOUT")) {
                    layout = match.captured(2).section(QLatin1Char(','), 0, 0);
                } else if (match.hasMatch()) {
                    variant = match.captured(2).section(QLatin1Char(','), 0, 0);
                }
            }
        }
        m_layouts.append({layout.isEmpty() ? QStringLiteral("us") : layout, variant});
    }
}

void Keyboard::save()
{
    QStringList layouts;
    QStringList variants;
    for (const Layout &entry : std::as_const(m_layouts)) {
        layouts.append(entry.layout);
        variants.append(entry.variant);
    }
    KSharedConfigPtr config = KSharedConfig::openConfig(settingsFile);
    KConfigGroup group = config->group(settingsGroup);
    const auto flags = KConfigBase::Persistent | KConfigBase::Notify;
    group.writeEntry("Use", true, flags);
    group.writeEntry("LayoutList", layouts.join(QLatin1Char(',')), flags);
    group.writeEntry("VariantList", variants.join(QLatin1Char(',')), flags);
    group.deleteEntry("DisplayNames", flags);
    config->sync();
    // KWin reads the layouts again when told so.
    QDBusConnection::sessionBus().send(QDBusMessage::createSignal(QStringLiteral("/Layouts"), QStringLiteral("org.kde.keyboard"), QStringLiteral("reloadConfig")));
    Q_EMIT changed();
}

QVariantList Keyboard::layouts() const
{
    QVariantList list;
    for (const Layout &entry : m_layouts) {
        list.append(QVariantMap{{QStringLiteral("layout"), entry.layout}, {QStringLiteral("variant"), entry.variant}, {QStringLiteral("name"), nameOf(entry.layout, entry.variant)}});
    }
    return list;
}

QVariantList Keyboard::available() const
{
    return m_available;
}

void Keyboard::add(const QString &layout, const QString &variant)
{
    for (const Layout &entry : std::as_const(m_layouts)) {
        if (entry.layout == layout && entry.variant == variant) {
            return;
        }
    }
    m_layouts.append({layout, variant});
    save();
}

void Keyboard::remove(int index)
{
    // There is always one to type with.
    if (index < 0 || index >= m_layouts.size() || m_layouts.size() < 2) {
        return;
    }
    m_layouts.removeAt(index);
    save();
}

void Keyboard::makeFirst(int index)
{
    if (index <= 0 || index >= m_layouts.size()) {
        return;
    }
    m_layouts.move(index, 0);
    save();
}

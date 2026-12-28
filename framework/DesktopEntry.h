#pragma once
#include <QFile>
#include <QHash>
#include <QLocale>
#include <QStandardPaths>
#include <QStringList>
#include <algorithm>

namespace DesktopEntry {
// The main section of a launcher entry, as its keys and values.
inline QHash<QString, QString> readEntry(const QString &path)
{
    QHash<QString, QString> values;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        // Prefer a localized label in the order requested by this session.
    for (const QString &key : {QStringLiteral("Name"), QStringLiteral("GenericName"),
                               QStringLiteral("Comment"), QStringLiteral("Keywords")}) {
        for (QString language : QLocale().uiLanguages()) {
            language.replace(QLatin1Char('-'), QLatin1Char('_'));
            const auto localized = values.value(key + QLatin1Char('[') + language + QLatin1Char(']'));
            if (!localized.isEmpty()) {
                values.insert(key, localized);
                break;
            }
        }
    }
    return values;
    }
    bool inMain = false;
    const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
    for (const QString &raw : lines) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            inMain = line == QLatin1String("[Desktop Entry]");
            continue;
        }
        const int equals = line.indexOf(QLatin1Char('='));
        if (inMain && equals > 0 && !line.startsWith(QLatin1Char('#'))) {
            values.insert(line.left(equals).trimmed(), line.mid(equals + 1).trimmed());
        }
    }
    // Prefer a localized label in the order requested by this session.
    for (const QString &key : {QStringLiteral("Name"), QStringLiteral("GenericName"),
                               QStringLiteral("Comment"), QStringLiteral("Keywords")}) {
        for (QString language : QLocale().uiLanguages()) {
            language.replace(QLatin1Char('-'), QLatin1Char('_'));
            const auto localized = values.value(key + QLatin1Char('[') + language + QLatin1Char(']'));
            if (!localized.isEmpty()) {
                values.insert(key, localized);
                break;
            }
        }
    }
    return values;
}

inline bool isTrue(const QString &value)
{
    return value.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0;
}

// An entry can be for some desktops only, named in a list; this session names its own.
inline bool forThisDesktop(const QHash<QString, QString> &entry)
{
    const QStringList here = qEnvironmentVariable("XDG_CURRENT_DESKTOP").split(QLatin1Char(':'), Qt::SkipEmptyParts);
    const auto names = [&](const QString &key) {
        return entry.value(key).split(QLatin1Char(';'), Qt::SkipEmptyParts);
    };
    const auto anyHere = [&](const QStringList &desktops) {
        return std::any_of(desktops.begin(), desktops.end(), [&](const QString &desktop) {
            return here.contains(desktop);
        });
    };
    const QStringList only = names(QStringLiteral("OnlyShowIn"));
    return (only.isEmpty() || anyHere(only)) && !anyHere(names(QStringLiteral("NotShowIn")));
}

inline bool visible(const QHash<QString, QString> &entry)
{
    const auto required = entry.value(QStringLiteral("TryExec"));
    return entry.value(QStringLiteral("Type")) == QLatin1String("Application")
        && !entry.value(QStringLiteral("Name")).isEmpty()
        && !isTrue(entry.value(QStringLiteral("NoDisplay")))
        && !isTrue(entry.value(QStringLiteral("Hidden")))
        && forThisDesktop(entry)
        && (required.isEmpty() || !QStandardPaths::findExecutable(required).isEmpty());
}
}

#pragma once

#include <QFile>
#include <QRegularExpression>
#include <QStringList>

namespace SystemFacts {
inline QString firstLineOf(const QString &path, const QString &key)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    // Read whole: the files under /proc report no size, so never look "at the end".
    const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
    for (const QString &raw : lines) {
        const QString line = raw.trimmed();
        if (line.startsWith(key)) {
            return line.mid(key.size()).trimmed();
        }
    }
    return {};
}

inline QString systemVersion()
{
    // The release WaveOS is built on; WaveOS has no version numbers of its own yet.
    return firstLineOf(QStringLiteral("/etc/os-release"), QStringLiteral("VERSION_ID=")).remove(QLatin1Char('"'));
}

inline QString processor()
{
    return firstLineOf(QStringLiteral("/proc/cpuinfo"), QStringLiteral("model name")).remove(QRegularExpression(QStringLiteral("^\\s*:\\s*")));
}

inline QString memory()
{
    // "MemTotal:       8123456 kB"
    const QString total = firstLineOf(QStringLiteral("/proc/meminfo"), QStringLiteral("MemTotal:"));
    const qreal gigabytes = total.section(QLatin1Char(' '), 0, 0).toDouble() / (1024 * 1024);
    if (gigabytes <= 0) return {};
    return QStringLiteral("%1 GB").arg(qRound(gigabytes));
}

} // namespace SystemFacts

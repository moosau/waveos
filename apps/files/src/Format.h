#pragma once

#include <QDateTime>
#include <QHash>
#include <QLocale>
#include <QString>

// Sizes and dates written as Files writes them.
namespace Format
{
// "Zero bytes", "512 bytes", "4 KB", "1.5 MB", "3.21 GB": in thousands, as WaveOS counts.
inline QString size(qint64 bytes)
{
    if (bytes < 0) {
        return QStringLiteral("--");
    }
    if (bytes == 0) {
        return QStringLiteral("Zero bytes");
    }
    if (bytes < 1000) {
        return bytes == 1 ? QStringLiteral("1 byte") : QStringLiteral("%1 bytes").arg(bytes);
    }
    static const char *units[] = {"KB", "MB", "GB", "TB", "PB"};
    double value = bytes / 1000.0;
    int unit = 0;
    while (value >= 999.5 && unit < 4) {
        value /= 1000.0;
        ++unit;
    }
    const int decimals = unit == 0 ? 0 : unit == 1 ? 1 : 2;
    QString number = QLocale().toString(value, 'f', decimals);
    // 1.0 MB is written 1 MB.
    if (decimals > 0) {
        const QChar point = QLocale().decimalPoint().at(0);
        while (number.endsWith(QLatin1Char('0'))) {
            number.chop(1);
        }
        if (number.endsWith(point)) {
            number.chop(1);
        }
    }
    return number + QLatin1Char(' ') + QLatin1String(units[unit]);
}

// "Today at 11:31", "Yesterday at 21:04", "16 Nov 2026 at 11:31".
inline QString date(const QDateTime &when)
{
    if (!when.isValid()) {
        return QStringLiteral("--");
    }
    const QDateTime local = when.toLocalTime();
    const QDate today = QDate::currentDate();
    const QString time = QLocale().toString(local.time(), QLocale::ShortFormat);
    if (local.date() == today) {
        return QStringLiteral("Today at %1").arg(time);
    }
    if (local.date() == today.addDays(-1)) {
        return QStringLiteral("Yesterday at %1").arg(time);
    }
    return QStringLiteral("%1 at %2").arg(QLocale().toString(local.date(), QStringLiteral("d MMM yyyy")), time);
}

// "Monday, 16 November 2026 at 11:31", for Get Info.
inline QString longDate(const QDateTime &when)
{
    if (!when.isValid()) {
        return QStringLiteral("--");
    }
    const QDateTime local = when.toLocalTime();
    return QStringLiteral("%1 at %2").arg(QLocale().toString(local.date(), QStringLiteral("dddd, d MMMM yyyy")),
                                          QLocale().toString(local.time(), QLocale::ShortFormat));
}

// What WaveOS calls a kind of file, where it has a name of its own for it ("Log File",
// "Plain Text Document", "PNG image"), from its type or, for a few, the end of its name;
// empty where it has none, and the type's own description is used.
inline QString kind(const QString &mimeType, const QString &fileName)
{
    const QString suffix = fileName.section(QLatin1Char('.'), -1).toLower();
    if (fileName.contains(QLatin1Char('.'))) {
        static const QHash<QString, QString> bySuffix{
            {QStringLiteral("log"), QStringLiteral("Log File")},
            {QStringLiteral("md"), QStringLiteral("Markdown Document")},
            {QStringLiteral("markdown"), QStringLiteral("Markdown Document")},
        };
        const QString named = bySuffix.value(suffix);
        if (!named.isEmpty()) {
            return named;
        }
    }
    static const QHash<QString, QString> byType{
        {QStringLiteral("text/x-log"), QStringLiteral("Log File")},
        {QStringLiteral("text/plain"), QStringLiteral("Plain Text Document")},
        {QStringLiteral("text/markdown"), QStringLiteral("Markdown Document")},
        {QStringLiteral("text/html"), QStringLiteral("HTML text")},
        {QStringLiteral("text/csv"), QStringLiteral("comma-separated values")},
        {QStringLiteral("text/rtf"), QStringLiteral("Rich Text Document")},
        {QStringLiteral("application/rtf"), QStringLiteral("Rich Text Document")},
        {QStringLiteral("application/x-shellscript"), QStringLiteral("Shell Script")},
        {QStringLiteral("text/x-python3"), QStringLiteral("Python Script")},
        {QStringLiteral("text/x-python"), QStringLiteral("Python Script")},
        {QStringLiteral("application/pdf"), QStringLiteral("PDF document")},
        {QStringLiteral("image/png"), QStringLiteral("PNG image")},
        {QStringLiteral("image/jpeg"), QStringLiteral("JPEG image")},
        {QStringLiteral("image/gif"), QStringLiteral("GIF image")},
        {QStringLiteral("image/tiff"), QStringLiteral("TIFF image")},
        {QStringLiteral("image/heif"), QStringLiteral("HEIF image")},
        {QStringLiteral("image/webp"), QStringLiteral("WebP image")},
        {QStringLiteral("image/bmp"), QStringLiteral("Windows BMP image")},
        {QStringLiteral("image/svg+xml"), QStringLiteral("SVG document")},
        {QStringLiteral("video/mp4"), QStringLiteral("MPEG-4 movie")},
        {QStringLiteral("video/quicktime"), QStringLiteral("MOV movie")},
        {QStringLiteral("audio/mpeg"), QStringLiteral("MP3 audio")},
        {QStringLiteral("audio/mp4"), QStringLiteral("MPEG-4 audio")},
        {QStringLiteral("audio/x-wav"), QStringLiteral("Waveform audio")},
        {QStringLiteral("audio/vnd.wave"), QStringLiteral("Waveform audio")},
        {QStringLiteral("application/zip"), QStringLiteral("ZIP archive")},
        {QStringLiteral("application/x-tar"), QStringLiteral("tar archive")},
        {QStringLiteral("application/x-compressed-tar"), QStringLiteral("gzip compressed archive")},
        {QStringLiteral("application/gzip"), QStringLiteral("gzip compressed archive")},
        {QStringLiteral("application/json"), QStringLiteral("JSON")},
        {QStringLiteral("application/msword"), QStringLiteral("Microsoft Word document")},
        {QStringLiteral("application/vnd.openxmlformats-officedocument.wordprocessingml.document"), QStringLiteral("Microsoft Word document")},
        {QStringLiteral("application/vnd.ms-excel"), QStringLiteral("Microsoft Excel workbook")},
        {QStringLiteral("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"), QStringLiteral("Microsoft Excel workbook")},
        {QStringLiteral("application/vnd.ms-powerpoint"), QStringLiteral("Microsoft PowerPoint presentation")},
        {QStringLiteral("application/vnd.openxmlformats-officedocument.presentationml.presentation"), QStringLiteral("Microsoft PowerPoint presentation")},
        {QStringLiteral("application/x-executable"), QStringLiteral("Unix Executable File")},
        {QStringLiteral("application/x-pie-executable"), QStringLiteral("Unix Executable File")},
        {QStringLiteral("application/x-sharedlib"), QStringLiteral("Unix Executable File")},
        {QStringLiteral("application/octet-stream"), QStringLiteral("Document")},
        {QStringLiteral("application/x-zerosize"), QStringLiteral("Document")},
    };
    return byType.value(mimeType);
}
}

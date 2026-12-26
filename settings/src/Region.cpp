#include "Region.h"

#include <QCollator>
#include <QDateTime>
#include <QLocale>
#include <QProcess>
#include <QVariantMap>

#include <algorithm>

Region::Region(QObject *parent)
    : QObject(parent)
{
    QProcess process;
    process.start(QStringLiteral("locale"), {QStringLiteral("-a")});
    process.waitForFinished(3000);
    const QStringList names = QString::fromUtf8(process.readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    QStringList seen;
    for (const QString &raw : names) {
        // en_GB.utf8 is offered as en_GB.UTF-8; C, POSIX and the ones without UTF-8 are not.
        if (!raw.contains(QLatin1Char('_')) || !raw.endsWith(QLatin1String(".utf8"), Qt::CaseInsensitive)) {
            continue;
        }
        const QString base = raw.section(QLatin1Char('.'), 0, 0);
        if (seen.contains(base)) {
            continue;
        }
        seen.append(base);
        const QLocale locale(base);
        // The language by itself: a locale's own name for it can carry the region already
        // ("American English"), which the region in brackets would then say twice.
        const QString language = QLocale::languageToString(locale.language());
        const QString region = QLocale::territoryToString(locale.territory());
        QString capitalized = language;
        if (!capitalized.isEmpty()) {
            capitalized[0] = capitalized.at(0).toUpper();
        }
        m_locales.append(QVariantMap{
            {QStringLiteral("name"), base + QStringLiteral(".UTF-8")},
            {QStringLiteral("language"), capitalized},
            {QStringLiteral("region"), region},
            {QStringLiteral("label"), capitalized + QStringLiteral(" (") + region + QLatin1Char(')')},
        });
    }
    QCollator collator;
    std::sort(m_locales.begin(), m_locales.end(), [&collator](const QVariant &a, const QVariant &b) {
        return collator.compare(a.toMap().value(QStringLiteral("label")).toString(), b.toMap().value(QStringLiteral("label")).toString()) < 0;
    });
}

QVariantList Region::locales() const
{
    return m_locales;
}

QVariantMap Region::sample(const QString &name) const
{
    const QLocale locale(name.section(QLatin1Char('.'), 0, 0));
    const QDateTime now = QDateTime::currentDateTime();
    return QVariantMap{
        {QStringLiteral("date"), locale.toString(now.date(), QLocale::LongFormat)},
        {QStringLiteral("time"), locale.toString(now.time(), QLocale::ShortFormat)},
        {QStringLiteral("number"), locale.toString(1234567.89, 'f', 2)},
        {QStringLiteral("currency"), locale.toCurrencyString(1234.5)},
    };
}

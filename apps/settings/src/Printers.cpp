#include "Printers.h"

#include <QDBusConnection>
#include <QDir>
#include <QFile>
#include <QLocale>
#include <QProcess>
#include <QStandardPaths>
#include <QRegularExpression>
#include <QUrl>
#include <QVariantMap>

#include <algorithm>

namespace
{
// A program's output, waited for briefly: CUPS answers at once from its own state.
QString output(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(4000)) {
        process.kill();
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput());
}

// lpoptions prints key=value pairs, values with spaces quoted with ' or ".
QVariantMap options(const QString &text)
{
    QVariantMap map;
    static const QRegularExpression pair(QStringLiteral("([\\w-]+)=('([^']*)'|\"([^\"]*)\"|(\\S*))"));
    auto matches = pair.globalMatch(text);
    while (matches.hasNext()) {
        const auto match = matches.next();
        const QString value = !match.captured(3).isNull() ? match.captured(3) : !match.captured(4).isNull() ? match.captured(4) : match.captured(5);
        map.insert(match.captured(1), value);
    }
    return map;
}

// A printer found on the network is named in its address:
// ipp://Office%20Printer._ipp._tcp.local/ or dnssd://Office%20Printer._ipp._tcp.local/...
QString nameFromUri(const QString &uri)
{
    const QUrl url(uri);
    QString host = QUrl::fromPercentEncoding(url.host().toUtf8());
    if (host.isEmpty()) {
        host = QUrl::fromPercentEncoding(uri.section(QStringLiteral("://"), 1).section(QLatin1Char('/'), 0, 0).toUtf8());
    }
    return host.section(QStringLiteral("._"), 0, 0);
}

// CUPS takes letters, digits, '-' and '_' in a queue's name.
QString queueName(const QString &name)
{
    QString result;
    for (const QChar c : name) {
        result += (c.isLetterOrNumber() || c == QLatin1Char('-') || c == QLatin1Char('_')) ? c : QLatin1Char('_');
    }
    return result.isEmpty() ? QStringLiteral("Printer") : result;
}
}

Printers::Printers(QObject *parent)
    : QObject(parent)
{
    refresh();
}

QVariantList Printers::printers() const
{
    return m_printers;
}

QVariantList Printers::nearby() const
{
    return m_nearby;
}

bool Printers::searching() const
{
    return m_searching;
}

QVariantList Printers::scanners() const
{
    return m_scanners;
}

bool Printers::scanning() const
{
    return m_scanning;
}

bool Printers::busy() const
{
    return m_running > 0;
}

QString Printers::problem() const
{
    return m_problem;
}

void Printers::refresh()
{
    const QString defaultLine = output(QStringLiteral("lpstat"), {QStringLiteral("-d")});
    const QString defaultName = defaultLine.contains(QLatin1Char(':')) ? defaultLine.section(QLatin1Char(':'), 1).trimmed() : QString();

    m_printers.clear();
    // "printer Office is idle.  enabled since ..." / "printer Office disabled since ..."
    static const QRegularExpression line(QStringLiteral("^printer (\\S+) (.*)$"));
    const QStringList lines = output(QStringLiteral("lpstat"), {QStringLiteral("-p")}).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString &raw : lines) {
        const auto match = line.match(raw);
        if (!match.hasMatch()) {
            continue;
        }
        const QString name = match.captured(1);
        const QString rest = match.captured(2);
        const QVariantMap details = options(output(QStringLiteral("lpoptions"), {QStringLiteral("-p"), name}));
        QString state = QStringLiteral("Idle");
        if (rest.contains(QLatin1String("disabled"))) {
            state = QStringLiteral("Paused");
        } else if (rest.contains(QLatin1String("printing"))) {
            state = QStringLiteral("Printing");
        }
        m_printers.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("info"), details.value(QStringLiteral("printer-info"), name)},
            {QStringLiteral("model"), details.value(QStringLiteral("printer-make-and-model"))},
            {QStringLiteral("location"), details.value(QStringLiteral("printer-location"))},
            {QStringLiteral("state"), state},
            {QStringLiteral("isDefault"), name == defaultName},
        });
    }
    Q_EMIT changed();
}

void Printers::search()
{
    if (m_searching) {
        return;
    }
    m_searching = true;
    m_nearby.clear();
    Q_EMIT nearbyChanged();
    // driverless lists the printers on the network that need no driver, one address a line.
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process] {
        process->deleteLater();
        QStringList added;
        for (const QVariant &printer : std::as_const(m_printers)) {
            added.append(printer.toMap().value(QStringLiteral("info")).toString());
        }
        const QStringList uris = QString::fromUtf8(process->readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        QStringList seen;
        for (const QString &uri : uris) {
            const QString name = nameFromUri(uri.trimmed());
            if (name.isEmpty() || seen.contains(name) || added.contains(name)) {
                continue;
            }
            seen.append(name);
            m_nearby.append(QVariantMap{{QStringLiteral("uri"), uri.trimmed()}, {QStringLiteral("name"), name}});
        }
        m_searching = false;
        Q_EMIT nearbyChanged();
    });
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            process->deleteLater();
            m_searching = false;
            Q_EMIT nearbyChanged();
        }
    });
    process->start(QStringLiteral("driverless"), {});
}

void Printers::findScanners()
{
    if (m_scanning) {
        return;
    }
    // The HP SANE backend aborts in libdbus if discovery has no system bus.
    if (!QDBusConnection::systemBus().isConnected()) {
        m_problem = tr("Scanner discovery requires the system bus.");
        Q_EMIT changed();
        return;
    }
    m_scanning = true;
    Q_EMIT scannersChanged();
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process] {
        process->deleteLater();
        m_scanners.clear();
        // "device `escl:https://...' is a HP OfficeJet flatbed scanner"
        static const QRegularExpression line(QStringLiteral("^device `([^']+)' is a (.+)$"));
        const QStringList lines = QString::fromUtf8(process->readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        for (const QString &raw : lines) {
            const auto match = line.match(raw.trimmed());
            if (match.hasMatch()) {
                m_scanners.append(QVariantMap{{QStringLiteral("device"), match.captured(1)}, {QStringLiteral("name"), match.captured(2)}});
            }
        }
        m_scanning = false;
        Q_EMIT scannersChanged();
    });
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            process->deleteLater();
            m_scanning = false;
            Q_EMIT scannersChanged();
        }
    });
    process->start(QStringLiteral("scanimage"), {QStringLiteral("-L")});
}

void Printers::run(const QString &program, const QStringList &arguments, const QString &failure)
{
    ++m_running;
    m_problem.clear();
    Q_EMIT changed();
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process, failure](int code, QProcess::ExitStatus status) {
        process->deleteLater();
        --m_running;
        if (status != QProcess::NormalExit || code != 0) {
            const QString why = QString::fromUtf8(process->readAllStandardError()).trimmed();
            m_problem = why.isEmpty() ? failure : failure + QStringLiteral(" ") + why;
        }
        refresh();
    });
    process->start(program, arguments);
}

void Printers::add(const QString &uri, const QString &name)
{
    // Asks the printer what it can do, which takes a few seconds.
    run(QStringLiteral("lpadmin"), {QStringLiteral("-p"), queueName(name), QStringLiteral("-D"), name, QStringLiteral("-E"), QStringLiteral("-v"), uri, QStringLiteral("-m"), QStringLiteral("everywhere")},
        QStringLiteral("The printer could not be added."));
    m_nearby.erase(std::remove_if(m_nearby.begin(), m_nearby.end(), [&uri](const QVariant &entry) {
        return entry.toMap().value(QStringLiteral("uri")).toString() == uri;
    }), m_nearby.end());
    Q_EMIT nearbyChanged();
}

void Printers::remove(const QString &name)
{
    run(QStringLiteral("lpadmin"), {QStringLiteral("-x"), name}, QStringLiteral("The printer could not be removed."));
}

void Printers::makeDefault(const QString &name)
{
    run(QStringLiteral("lpadmin"), {QStringLiteral("-d"), name}, QStringLiteral("The default printer could not be changed."));
}

QString Printers::paperSize() const
{
    // This account's, then the computer's, then what the region uses.
    const QString mine = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/papersize");
    for (const QString &path : {mine, QStringLiteral("/etc/papersize")}) {
        QFile file(path);
        if (file.open(QIODevice::ReadOnly)) {
            const QString size = QString::fromUtf8(file.readAll()).trimmed().toLower();
            if (!size.isEmpty()) {
                return size;
            }
        }
    }
    const QLocale::Country country = QLocale().territory();
    return country == QLocale::UnitedStates || country == QLocale::Canada || country == QLocale::Mexico ? QStringLiteral("letter")
                                                                                                       : QStringLiteral("a4");
}

void Printers::setPaperSize(const QString &size)
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    QDir().mkpath(dir);
    QFile file(dir + QStringLiteral("/papersize"));
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(size.toUtf8() + '\n');
    }
    // CUPS's default for this account's printing (~/.cups/lpoptions), as libpaper's name
    // is not CUPS's.
    const QString media = size == QLatin1String("a4") ? QStringLiteral("A4") : size == QLatin1String("a5") ? QStringLiteral("A5")
                        : size == QLatin1String("letter") ? QStringLiteral("Letter") : QStringLiteral("Legal");
    QProcess::startDetached(QStringLiteral("lpoptions"), {QStringLiteral("-o"), QStringLiteral("media=") + media});
    Q_EMIT paperSizeChanged();
}

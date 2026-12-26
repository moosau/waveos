#include "Updates.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

#include <cmath>

namespace
{
// Where the programs that check and update leave what they know (updater/ in the
// repository names the same files).
const QString sharedFolder = QStringLiteral("/var/lib/waveos");
const QString foundFile = QStringLiteral("/var/lib/waveos/update.json");
const QString stateFile = QStringLiteral("/var/lib/waveos/update-state");
// "<stages done> <stages in all> <when it started, in seconds since 1970>".
const QString progressFile = QStringLiteral("/var/lib/waveos/update-progress");
const QString installedFile = QStringLiteral("/usr/share/waveos/VERSION");
// Only root may read it; that it is there is enough.
const QString tokenFile = QStringLiteral("/etc/waveos/update-token");
// "<when, in seconds since 1970>": the update put off to a time chosen in Settings
// (updater/waveos-update-schedule).
const QString scheduledFile = QStringLiteral("/var/lib/waveos/update-scheduled");
const QString scheduleService = QStringLiteral("waveos-update-schedule@%1.service");
// A time asked for that went by this long ago, and the update did not start (the computer
// was off): it is forgotten.
constexpr qint64 scheduleGrace = 10 * 60;
// The release this account said "later" to.
const QString putOffFile = QStringLiteral("waveos/update-put-off");

const QString services = QStringLiteral("systemctl");
const QString updateService = QStringLiteral("waveos-update.service");
const QString checkService = QStringLiteral("waveos-update-check.service");

const QString running = QStringLiteral("running");
const QString done = QStringLiteral("done");
const QString failed = QStringLiteral("failed");

// How often the minutes left are worked out again while an update runs.
constexpr int tickInterval = 30 * 1000;

QString putOffPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + putOffFile;
}

QString contents(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).trimmed() : QString();
}

// When the computer last started, in seconds since 1970: the kernel's "btime", or 0
// when it cannot be read. Read whole: a file of /proc says it is empty, so reading it
// line by line until its end reads nothing, and every update ever done looked as if it
// had been done since the computer started.
qint64 bootTime()
{
    static const qint64 boot = [] {
        QFile stat(QStringLiteral("/proc/stat"));
        if (stat.open(QIODevice::ReadOnly)) {
            const QList<QByteArray> lines = stat.readAll().split('\n');
            for (const QByteArray &line : lines) {
                if (line.startsWith("btime ")) {
                    return line.mid(6).trimmed().toLongLong();
                }
            }
        }
        return qint64(0);
    }();
    return boot;
}

// "0.10.2" as (0, 10, 2), so that versions compare as numbers do.
QList<int> numbers(const QString &version)
{
    QList<int> parts;
    for (const QString &part : version.section(QLatin1Char('v'), -1).split(QLatin1Char('.'))) {
        parts.append(part.toInt());
    }
    return parts;
}

// Whether `version` is a later release than `installed`.
bool isLater(const QString &version, const QString &installed)
{
    if (version.isEmpty()) {
        return false;
    }
    if (installed.isEmpty()) {
        return true;
    }
    QList<int> a = numbers(version);
    QList<int> b = numbers(installed);
    while (a.size() < b.size()) {
        a.append(0);
    }
    while (b.size() < a.size()) {
        b.append(0);
    }
    return a > b;
}
}

Updates::Updates(QObject *parent)
    : QObject(parent)
{
    // The files are replaced, not written into, so it is their directory that is watched.
    QDir().mkpath(sharedFolder);
    m_watcher.addPath(sharedFolder);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Updates::read);

    m_ticker.setInterval(tickInterval);
    connect(&m_ticker, &QTimer::timeout, this, &Updates::changed);

    connect(&m_checker, &QProcess::finished, this, [this](int code, QProcess::ExitStatus how) {
        m_checking = false;
        m_checkFailed = how != QProcess::NormalExit || code != 0;
        read();
    });
    connect(&m_checker, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            m_checking = false;
            m_checkFailed = true;
            Q_EMIT changed();
        }
    });
    read();
}

void Updates::read()
{
    const QJsonObject found = QJsonDocument::fromJson(contents(foundFile).toUtf8()).object();
    m_version = found.value(QStringLiteral("version")).toString();
    m_notes = found.value(QStringLiteral("notes")).toString();
    m_released = found.value(QStringLiteral("published")).toString();
    m_installed = contents(installedFile);
    // Only a release later than the one installed now: what was found before an update
    // installed it names the release that is now installed.
    m_newer = found.value(QStringLiteral("newer")).toBool() && isLater(m_version, m_installed);
    m_scheduledAt = contents(scheduledFile).toLongLong();
    m_putOff = contents(putOffPath());
    m_canCheck = QFileInfo::exists(tokenFile);

    // "running <stage>", "done", or "failed <why>".
    const QString state = contents(stateFile);
    const QString word = state.section(QLatin1Char(' '), 0, 0);
    const QString rest = state.section(QLatin1Char(' '), 1);
    if (word == running) {
        m_followed = true;
    }
    if (m_followed) {
        m_state = word;
        m_detail = rest;
    }

    // What was written before the computer last started is over: an update that was
    // running then was cut short, and one that was done has been restarted into.
    const qint64 written = QFileInfo(stateFile).lastModified().toSecsSinceEpoch();
    const qint64 boot = bootTime();
    const bool fresh = !state.isEmpty() && boot > 0 && written >= boot;
    m_status = fresh ? word : QString();
    m_statusDetail = fresh ? rest : QString();

    const QStringList progress = contents(progressFile).split(QLatin1Char(' '), Qt::SkipEmptyParts);
    m_stagesDone = progress.value(0).toInt();
    m_stages = progress.value(1).toInt();
    m_startedAt = progress.value(2).toLongLong();

    if (m_status == running) {
        m_ticker.start();
    } else {
        m_ticker.stop();
    }
    Q_EMIT changed();
}

bool Updates::offered() const
{
    return m_newer && m_version != m_putOff && m_state.isEmpty();
}

bool Updates::available() const
{
    return m_newer;
}

QString Updates::version() const
{
    return m_version;
}

QString Updates::notes() const
{
    return m_notes;
}

QString Updates::released() const
{
    return m_released;
}

QString Updates::installed() const
{
    return m_installed;
}

QString Updates::state() const
{
    return m_state;
}

QString Updates::detail() const
{
    return m_status.isEmpty() ? m_detail : m_statusDetail;
}

QString Updates::status() const
{
    return m_status;
}

double Updates::progress() const
{
    if (m_status != running || m_stages <= 0) {
        return -1;
    }
    return qBound(0.0, double(m_stagesDone) / m_stages, 1.0);
}

int Updates::minutesLeft() const
{
    // Nothing to go by until a stage has finished: the first ones say little about the
    // rest, but they say something.
    if (m_status != running || m_stages <= 0 || m_stagesDone <= 0 || m_startedAt <= 0) {
        return -1;
    }
    const qint64 spent = QDateTime::currentSecsSinceEpoch() - m_startedAt;
    const double each = double(spent) / m_stagesDone;
    const double left = each * std::max(0, m_stages - m_stagesDone);
    return std::max(1, int(std::ceil(left / 60.0)));
}

qint64 Updates::scheduledAt() const
{
    if (m_scheduledAt <= 0 || m_status == running) {
        return 0;
    }
    return m_scheduledAt + scheduleGrace < QDateTime::currentSecsSinceEpoch() ? 0 : m_scheduledAt;
}

void Updates::schedule(qint64 when)
{
    if (when <= QDateTime::currentSecsSinceEpoch()) {
        return;
    }
    m_scheduledAt = when;
    QProcess::startDetached(services, {QStringLiteral("start"), QStringLiteral("--no-block"), scheduleService.arg(when)});
    Q_EMIT changed();
}

void Updates::unschedule()
{
    m_scheduledAt = 0;
    QProcess::startDetached(services, {QStringLiteral("start"), QStringLiteral("--no-block"), scheduleService.arg(QStringLiteral("cancel"))});
    Q_EMIT changed();
}

bool Updates::canCheck() const
{
    return m_canCheck;
}

bool Updates::checking() const
{
    return m_checking;
}

bool Updates::checkFailed() const
{
    return m_checkFailed;
}

void Updates::accept()
{
    m_followed = true;
    m_state = running;
    m_detail = QString();
    m_status = running;
    m_statusDetail = QString();
    m_stagesDone = 0;
    m_stages = 0;
    m_startedAt = 0;
    QProcess::startDetached(services, {QStringLiteral("start"), QStringLiteral("--no-block"), updateService});
    Q_EMIT changed();
}

void Updates::later()
{
    QDir().mkpath(QFileInfo(putOffPath()).absolutePath());
    QFile file(putOffPath());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(m_version.toUtf8());
    }
    m_putOff = m_version;
    Q_EMIT changed();
}

void Updates::acknowledge()
{
    m_followed = false;
    m_state.clear();
    m_detail.clear();
    // What failed is not offered again at once; the next check offers it anew.
    m_newer = false;
    Q_EMIT changed();
}

void Updates::restart()
{
    QProcess::startDetached(services, {QStringLiteral("reboot")});
}

void Updates::check()
{
    if (m_checking || m_status == running) {
        return;
    }
    m_checking = true;
    m_checkFailed = false;
    Q_EMIT changed();
    // Waits for the check to finish: it is a oneshot service, and takes seconds.
    m_checker.start(services, {QStringLiteral("start"), checkService});
}

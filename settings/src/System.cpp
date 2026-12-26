#include "System.h"

#include "VolumeOsd.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QGuiApplication>
#include <QDirIterator>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QScreen>
#include <QStandardPaths>
#include <QSysInfo>
#include <QVariantMap>

namespace
{
// The system's own tools, and what each is used for here.
const QString audio = QStringLiteral("wpctl");
// WaveOS's own, from screens/: the second desktop.
const QString secondScreen = QStringLiteral("waveos-screens");
const QString audioOutput = QStringLiteral("@DEFAULT_AUDIO_SINK@");

const int toolTimeout = 4000;

QString output(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(toolTimeout)) {
        process.kill();
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput()).trimmed();
}

// A line of `waveos-screens displays`: name, WxH+X+Y, primary|extra, label, refresh,
// scale, the screen it mirrors, kind.
QVariantMap displayFrom(const QString &line)
{
    const QStringList fields = line.split(QLatin1Char('\t'));
    static const QRegularExpression geometry(QStringLiteral("^(\\d+)x(\\d+)\\+(-?\\d+)\\+(-?\\d+)$"));
    const auto match = geometry.match(fields.value(1));
    if (fields.size() < 3 || !match.hasMatch()) {
        return {};
    }
    const qreal scale = fields.value(5).toDouble() > 0 ? fields.value(5).toDouble() : 1;
    const int width = match.captured(1).toInt();
    const int height = match.captured(2).toInt();
    return QVariantMap{
        {QStringLiteral("name"), fields.at(0)},
        {QStringLiteral("label"), fields.value(3)},
        {QStringLiteral("resolution"), QStringLiteral("%1 × %2").arg(qRound(width * scale)).arg(qRound(height * scale))},
        {QStringLiteral("refresh"), fields.value(4).isEmpty() ? QString() : QStringLiteral("%1 Hz").arg(fields.value(4))},
        {QStringLiteral("scale"), QStringLiteral("%1%").arg(qRound(scale * 100))},
        {QStringLiteral("x"), match.captured(3).toInt()},
        {QStringLiteral("y"), match.captured(4).toInt()},
        {QStringLiteral("width"), width},
        {QStringLiteral("height"), height},
        {QStringLiteral("primary"), fields.at(2) == QLatin1String("primary")},
        {QStringLiteral("mirrors"), fields.value(6)},
        {QStringLiteral("builtIn"), fields.value(7) == QLatin1String("Panel")},
    };
}

// A line of `waveos-screens devices`: id, kind, name.
QVariantMap deviceFrom(const QString &line)
{
    const QStringList fields = line.split(QLatin1Char('\t'));
    if (fields.size() < 3) {
        return {};
    }
    return QVariantMap{
        {QStringLiteral("id"), fields.at(0)},
        {QStringLiteral("kind"), fields.at(1)},
        {QStringLiteral("name"), fields.at(2)},
    };
}

QString firstLineOf(const QString &path, const QString &key)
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
}

System::System(QObject *parent)
    : QObject(parent)
{
    silenceKdeVolumeOsd();
    readVolume();
}

void System::open(const QString &pane)
{
    Q_EMIT openRequested(pane);
}

void System::readVolume()
{
    // "Volume: 0.40" or "Volume: 0.40 [MUTED]"
    const QString state = output(audio, {QStringLiteral("get-volume"), audioOutput});
    const auto match = QRegularExpression(QStringLiteral("([0-9.]+)")).match(state);
    m_volume = match.hasMatch() ? match.captured(1).toDouble() : 0;
    m_muted = state.contains(QStringLiteral("MUTED"));
}

qreal System::volume() const
{
    return m_volume;
}

void System::setVolume(qreal volume)
{
    volume = qBound(0.0, volume, 1.0);
    if (qFuzzyCompare(volume, m_volume)) {
        return;
    }
    m_volume = volume;
    QProcess::startDetached(audio, {QStringLiteral("set-volume"), audioOutput, QString::number(volume, 'f', 2)});
    Q_EMIT volumeChanged();
}

bool System::muted() const
{
    return m_muted;
}

void System::setMuted(bool muted)
{
    if (muted == m_muted) {
        return;
    }
    m_muted = muted;
    QProcess::startDetached(audio, {QStringLiteral("set-mute"), audioOutput, muted ? QStringLiteral("1") : QStringLiteral("0")});
    Q_EMIT volumeChanged();
}

QString System::computerName() const
{
    return QSysInfo::machineHostName();
}

QString System::systemVersion() const
{
    // The release WaveOS is built on; WaveOS has no version numbers of its own yet.
    return firstLineOf(QStringLiteral("/etc/os-release"), QStringLiteral("VERSION_ID=")).remove(QLatin1Char('"'));
}

QString System::processor() const
{
    return firstLineOf(QStringLiteral("/proc/cpuinfo"), QStringLiteral("model name")).remove(QRegularExpression(QStringLiteral("^\\s*:\\s*")));
}

QString System::memory() const
{
    // "MemTotal:       8123456 kB"
    const QString total = firstLineOf(QStringLiteral("/proc/meminfo"), QStringLiteral("MemTotal:"));
    const qreal gigabytes = total.section(QLatin1Char(' '), 0, 0).toDouble() / (1024 * 1024);
    return QStringLiteral("%1 GB").arg(qRound(gigabytes));
}

QString System::kernel() const
{
    return QSysInfo::kernelVersion();
}

namespace
{
// This program's own idea of the screens, for when waveos-screens cannot be asked. It is
// wrong in two ways that matter: mirrored screens are one, and on the second desktop
// there is only that screen.
QVariantList ownScreens()
{
    QVariantList screens;
    for (const QScreen *screen : QGuiApplication::screens()) {
        const QSize size = screen->size() * screen->devicePixelRatio();
        const QRect place = screen->geometry();
        screens.append(QVariantMap{
            {QStringLiteral("name"), screen->name()},
            {QStringLiteral("label"), screen->model()},
            {QStringLiteral("resolution"), QStringLiteral("%1 × %2").arg(size.width()).arg(size.height())},
            {QStringLiteral("refresh"), QStringLiteral("%1 Hz").arg(qRound(screen->refreshRate()))},
            {QStringLiteral("scale"), QStringLiteral("%1%").arg(qRound(screen->devicePixelRatio() * 100))},
            {QStringLiteral("x"), place.x()},
            {QStringLiteral("y"), place.y()},
            {QStringLiteral("width"), place.width()},
            {QStringLiteral("height"), place.height()},
            {QStringLiteral("primary"), screen == QGuiApplication::primaryScreen()},
            {QStringLiteral("mirrors"), QString()},
            {QStringLiteral("builtIn"), screen->name().startsWith(QLatin1String("eDP")) || screen->name().startsWith(QLatin1String("LVDS"))},
        });
    }
    return screens;
}

void statusLine(QVariantMap &status, const QString &line)
{
    const int equals = line.indexOf(QLatin1Char('='));
    if (equals > 0) {
        status.insert(line.left(equals), line.mid(equals + 1));
    }
}
}

// From the main desktop, which owns the displays, by way of waveos-screens.
QVariantList System::displays() const
{
    QVariantList screens;
    for (const QString &line : output(secondScreen, {QStringLiteral("displays")}).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QVariantMap screen = displayFrom(line);
        if (!screen.isEmpty()) {
            screens.append(screen);
        }
    }
    return screens.isEmpty() ? ownScreens() : screens;
}

QVariantMap System::secondScreenStatus() const
{
    QVariantMap status;
    for (const QString &line : output(secondScreen, {QStringLiteral("status")}).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        statusLine(status, line);
    }
    return status;
}

QVariantList System::inputDevices() const
{
    QVariantList devices;
    for (const QString &line : output(secondScreen, {QStringLiteral("devices")}).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QVariantMap device = deviceFrom(line);
        if (!device.isEmpty()) {
            devices.append(device);
        }
    }
    return devices;
}

void System::readScreens(bool devices)
{
    // One at a time: a pane that asks again before the answer comes gets that answer.
    if (m_readingScreens) {
        return;
    }
    m_readingScreens = true;
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process, devices]() {
        m_readingScreens = false;
        process->deleteLater();
        QVariantMap status;
        QVariantList screens;
        QVariantList found;
        enum { Status, Displays, Devices } part = Status;
        for (const QString &line : QString::fromUtf8(process->readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line == QLatin1String("[displays]")) {
                part = Displays;
            } else if (line == QLatin1String("[devices]")) {
                part = Devices;
            } else if (part == Status) {
                statusLine(status, line);
            } else if (part == Displays) {
                const QVariantMap screen = displayFrom(line);
                if (!screen.isEmpty()) {
                    screens.append(screen);
                }
            } else {
                const QVariantMap device = deviceFrom(line);
                if (!device.isEmpty()) {
                    found.append(device);
                }
            }
        }
        if (screens.isEmpty()) {
            screens = ownScreens();
        }
        Q_EMIT screensRead(screens, status, found, devices);
    });
    connect(process, &QProcess::errorOccurred, this, [this, process, devices](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart) {
            return;
        }
        m_readingScreens = false;
        process->deleteLater();
        Q_EMIT screensRead(ownScreens(), {}, {}, devices);
    });
    QStringList arguments{QStringLiteral("overview")};
    if (devices) {
        arguments << QStringLiteral("devices");
    }
    process->start(secondScreen, arguments);
}

// Starting takes a few seconds and stopping can; neither is waited for.
void System::startSecondScreen() const
{
    QProcess::startDetached(secondScreen, {QStringLiteral("start")});
}

void System::stopSecondScreen() const
{
    QProcess::startDetached(secondScreen, {QStringLiteral("stop")});
}

void System::setDisplayMode(const QString &mode, const QString &output) const
{
    QStringList arguments{QStringLiteral("mode"), mode};
    if (!output.isEmpty()) {
        arguments << output;
    }
    QProcess::startDetached(secondScreen, arguments);
}

void System::assignSecondScreenDevice(const QString &kind, const QString &id) const
{
    if (id.isEmpty()) {
        QProcess::execute(secondScreen, {QStringLiteral("clear"), kind});
    } else {
        QProcess::execute(secondScreen, {QStringLiteral("assign"), kind, id});
    }
}

QVariantMap System::outputModes(const QString &name) const
{
    const QJsonObject all = QJsonDocument::fromJson(output(QStringLiteral("kscreen-doctor"), {QStringLiteral("-j")}).toUtf8()).object();
    for (const QJsonValue &each : all.value(QStringLiteral("outputs")).toArray()) {
        const QJsonObject screen = each.toObject();
        if (screen.value(QStringLiteral("name")).toString() != name) {
            continue;
        }
        QVariantList modes;
        for (const QJsonValue &one : screen.value(QStringLiteral("modes")).toArray()) {
            const QJsonObject mode = one.toObject();
            const QJsonObject size = mode.value(QStringLiteral("size")).toObject();
            modes.append(QVariantMap{
                {QStringLiteral("id"), mode.value(QStringLiteral("id")).toVariant().toString()},
                {QStringLiteral("width"), size.value(QStringLiteral("width")).toInt()},
                {QStringLiteral("height"), size.value(QStringLiteral("height")).toInt()},
                {QStringLiteral("refresh"), mode.value(QStringLiteral("refreshRate")).toDouble()},
            });
        }
        // KScreen's rotations: 1 none, 2 a quarter left, 4 upside down, 8 a quarter right.
        const int turned = screen.value(QStringLiteral("rotation")).toInt(1);
        const QJsonArray preferred = screen.value(QStringLiteral("preferredModes")).toArray();
        return QVariantMap{
            {QStringLiteral("modes"), modes},
            {QStringLiteral("current"), screen.value(QStringLiteral("currentModeId")).toVariant().toString()},
            {QStringLiteral("preferred"), preferred.isEmpty() ? QString() : preferred.first().toVariant().toString()},
            {QStringLiteral("rotation"), turned == 2 ? QStringLiteral("left") : turned == 4 ? QStringLiteral("inverted") : turned == 8 ? QStringLiteral("right") : QStringLiteral("normal")},
            {QStringLiteral("brightness"), screen.value(QStringLiteral("brightness")).toDouble(1)},
            // The ICC profile it is shown through; empty for the standard one (sRGB).
            {QStringLiteral("colorProfile"), screen.value(QStringLiteral("iccProfilePath")).toString()},
        };
    }
    return {};
}

void System::setOutputMode(const QString &name, const QString &mode) const
{
    QProcess::startDetached(QStringLiteral("kscreen-doctor"), {QStringLiteral("output.%1.mode.%2").arg(name, mode)});
}

void System::setOutputRotation(const QString &name, const QString &rotation) const
{
    QProcess::startDetached(QStringLiteral("kscreen-doctor"), {QStringLiteral("output.%1.rotation.%2").arg(name, rotation)});
}

void System::setOutputBrightness(const QString &name, qreal brightness) const
{
    const int percent = qBound(0, qRound(brightness * 100), 100);
    QProcess::startDetached(QStringLiteral("kscreen-doctor"), {QStringLiteral("output.%1.brightness.%2").arg(name).arg(percent)});
}

void System::setOutputColorProfile(const QString &name, const QString &profile) const
{
    // An empty path is the standard profile again.
    QProcess::startDetached(QStringLiteral("kscreen-doctor"), {QStringLiteral("output.%1.iccprofile.%2").arg(name, profile)});
}

QVariantList System::colorProfiles() const
{
    QVariantList list;
    QStringList folders{QStringLiteral("/usr/share/color/icc"), QStringLiteral("/usr/local/share/color/icc"), QStringLiteral("/var/lib/colord/icc")};
    folders << QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/icc");
    for (const QString &folder : folders) {
        QDirIterator files(folder, {QStringLiteral("*.icc"), QStringLiteral("*.icm")}, QDir::Files, QDirIterator::Subdirectories);
        while (files.hasNext()) {
            const QFileInfo file(files.next());
            list.append(QVariantMap{{QStringLiteral("name"), file.completeBaseName()}, {QStringLiteral("value"), file.absoluteFilePath()}});
        }
    }
    return list;
}

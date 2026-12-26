#include "Sound.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#include <QVariantMap>

#include <cmath>

namespace
{
// PipeWire's PulseAudio service, which lists the devices as JSON, tells of changes and sets
// the default, and WirePlumber's tool, which sets a device's volume and mute as the shell's
// volume does.
const QString pulse = QStringLiteral("pactl");
const QString wireplumber = QStringLiteral("wpctl");
// PipeWire's player, for the alert sound.
const QString player = QStringLiteral("pw-play");
// PipeWire's settings of streams by their role, and the entry for alerts' in them.
const QString metadata = QStringLiteral("pw-metadata");
const QString routes = QStringLiteral("route-settings");
const QString alertRoute = QStringLiteral("restore.stream.Output/Audio.media.role:Notification");

const int toolTimeout = 4000;
// Changes come in bursts (a device and its card, both channels); the lists are read once
// they stop.
const int settleTime = 150;
// PulseAudio's full volume.
const double fullVolume = 65536.0;

QByteArray output(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(toolTimeout)) {
        process.kill();
        return {};
    }
    return process.readAllStandardOutput();
}

// What kind of device it is, in the words WaveOS's table uses: by the bus it is on, the
// port it plays through, or whether it is made by software.
QString typeOf(const QJsonObject &device)
{
    const QJsonObject props = device.value(QStringLiteral("properties")).toObject();
    const QString bus = props.value(QStringLiteral("device.bus")).toString();
    const QString api = props.value(QStringLiteral("device.api")).toString();
    const QString where = (device.value(QStringLiteral("name")).toString() + QLatin1Char(' ')
                           + device.value(QStringLiteral("active_port")).toString()).toLower();
    if (bus == QLatin1String("bluetooth") || api == QLatin1String("bluez5")) {
        return QStringLiteral("Bluetooth");
    }
    if (where.contains(QLatin1String("hdmi"))) {
        return QStringLiteral("HDMI");
    }
    if (where.contains(QLatin1String("displayport"))) {
        return QStringLiteral("DisplayPort");
    }
    if (bus == QLatin1String("usb")) {
        return QStringLiteral("USB");
    }
    if (props.value(QStringLiteral("node.virtual")).toString() == QLatin1String("true")
        || props.value(QStringLiteral("factory.name")).toString().contains(QLatin1String("null"))) {
        return QStringLiteral("Virtual");
    }
    return QStringLiteral("Built-in");
}

QVariantList devicesFrom(const QByteArray &json)
{
    QVariantList devices;
    const QJsonArray list = QJsonDocument::fromJson(json).array();
    for (const QJsonValue &value : list) {
        const QJsonObject device = value.toObject();
        const QString name = device.value(QStringLiteral("name")).toString();
        const QJsonObject props = device.value(QStringLiteral("properties")).toObject();
        // A source that only repeats what an output plays is not an input.
        if (name.endsWith(QLatin1String(".monitor")) || props.value(QStringLiteral("device.class")).toString() == QLatin1String("monitor")) {
            continue;
        }
        bool ok = false;
        const int id = props.value(QStringLiteral("object.id")).toString().toInt(&ok);
        if (!ok) {
            continue;
        }
        // The channels' volumes, as one.
        const QJsonObject channels = device.value(QStringLiteral("volume")).toObject();
        double sum = 0;
        for (const QJsonValue &channel : channels) {
            sum += channel.toObject().value(QStringLiteral("value")).toDouble();
        }
        const double volume = channels.isEmpty() ? 0 : sum / channels.size() / fullVolume;
        // How far it leans left (-1) or right (1), from its two front channels, as WaveOS's
        // Balance: the louder one stays where it is and the other is turned down.
        const double left = channels.value(QStringLiteral("front-left")).toObject().value(QStringLiteral("value")).toDouble(-1);
        const double right = channels.value(QStringLiteral("front-right")).toObject().value(QStringLiteral("value")).toDouble(-1);
        const bool stereo = channels.size() == 2 && left >= 0 && right >= 0;
        const double loudest = qMax(left, right);
        const double balance = stereo && loudest > 0 ? (right - left) / loudest : 0;
        QString description = device.value(QStringLiteral("description")).toString();
        if (description.isEmpty()) {
            description = name;
        }
        devices.append(QVariantMap{
            {QStringLiteral("id"), id},
            {QStringLiteral("name"), name},
            {QStringLiteral("description"), description},
            {QStringLiteral("type"), typeOf(device)},
            {QStringLiteral("volume"), qBound(0.0, volume, 1.0)},
            {QStringLiteral("muted"), device.value(QStringLiteral("mute")).toBool()},
            {QStringLiteral("stereo"), stereo},
            {QStringLiteral("balance"), qBound(-1.0, balance, 1.0)},
            {QStringLiteral("loudest"), stereo ? loudest / fullVolume : volume},
        });
    }
    return devices;
}

// The folders sound themes are in, the user's first.
QStringList soundFolders()
{
    QStringList folders;
    for (const QString &data : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation)) {
        folders.append(data + QStringLiteral("/sounds"));
    }
    return folders;
}

QString themeFolder(const QString &theme)
{
    for (const QString &folder : soundFolders()) {
        const QString path = folder + QLatin1Char('/') + theme;
        if (QFile::exists(path + QStringLiteral("/index.theme"))) {
            return path;
        }
    }
    return {};
}
}

Sound::Sound(QObject *parent)
    : QObject(parent)
{
    m_settle.setSingleShot(true);
    m_settle.setInterval(settleTime);
    connect(&m_settle, &QTimer::timeout, this, &Sound::read);

    connect(&m_events, &QProcess::readyReadStandardOutput, this, [this] {
        while (m_events.canReadLine()) {
            // "Event 'change' on sink #34"; a stream starting or stopping ("sink-input")
            // changes no device.
            const QByteArray line = m_events.readLine();
            if (line.contains(" on sink #") || line.contains(" on source #") || line.contains(" on server")) {
                m_settle.start();
            }
        }
    });
    // Should the event stream end (PipeWire started again), it is started again too.
    connect(&m_events, &QProcess::finished, this, [this] {
        QTimer::singleShot(2000, this, [this] {
            m_events.start(pulse, {QStringLiteral("subscribe")});
            m_settle.start();
        });
    });
    m_events.start(pulse, {QStringLiteral("subscribe")});

    // The sound themes, each once, by the name it gives itself.
    QStringList seen;
    for (const QString &folder : soundFolders()) {
        const QDir dir(folder);
        for (const QString &theme : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
            const QString index = dir.filePath(theme + QStringLiteral("/index.theme"));
            if (seen.contains(theme) || !QFile::exists(index)) {
                continue;
            }
            QSettings file(index, QSettings::IniFormat);
            file.beginGroup(QStringLiteral("Sound Theme"));
            if (file.value(QStringLiteral("Hidden")).toBool()) {
                continue;
            }
            seen.append(theme);
            m_themes.append(QVariantMap{
                {QStringLiteral("name"), file.value(QStringLiteral("Name"), theme).toString()},
                {QStringLiteral("value"), theme},
            });
        }
    }

    read();
}

Sound::~Sound()
{
    m_events.disconnect(this);
    m_events.kill();
    m_events.waitForFinished(500);
}

void Sound::read()
{
    m_outputs = devicesFrom(output(pulse, {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sinks")}));
    m_inputs = devicesFrom(output(pulse, {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sources")}));
    m_defaultOutput = QString::fromUtf8(output(pulse, {QStringLiteral("get-default-sink")})).trimmed();
    m_defaultInput = QString::fromUtf8(output(pulse, {QStringLiteral("get-default-source")})).trimmed();
    readAlerts();
    Q_EMIT changed();
}

void Sound::readAlerts()
{
    // "update: id:0 key:'restore.stream...Notification' value:'{...}' type:'Spa:String:JSON'"
    const QString listing = QString::fromUtf8(output(metadata, {QStringLiteral("-n"), routes, QStringLiteral("0"), alertRoute}));
    const int start = listing.indexOf(QStringLiteral("value:'"));
    const int end = listing.lastIndexOf(QStringLiteral("' type:"));
    if (start < 0 || end <= start) {
        return;
    }
    const QJsonObject route = QJsonDocument::fromJson(listing.mid(start + 7, end - start - 7).toUtf8()).object();
    // The channels' volumes are PipeWire's, on a scale the cube of the outputs' one.
    const QJsonArray volumes = route.value(QStringLiteral("volumes")).toArray();
    double sum = 0;
    for (const QJsonValue &each : volumes) {
        sum += each.toDouble();
    }
    m_alertVolume = volumes.isEmpty() ? 1 : qBound(0.0, std::cbrt(sum / volumes.size()), 1.0);
    m_alertOutput = route.value(QStringLiteral("target-node")).toString();
}

void Sound::writeAlerts()
{
    const double cube = m_alertVolume * m_alertVolume * m_alertVolume;
    QJsonObject route{
        {QStringLiteral("volume"), 1.0},
        {QStringLiteral("mute"), false},
        {QStringLiteral("volumes"), QJsonArray{cube, cube}},
        {QStringLiteral("channels"), QJsonArray{QStringLiteral("FL"), QStringLiteral("FR")}},
    };
    if (!m_alertOutput.isEmpty()) {
        route.insert(QStringLiteral("target-node"), m_alertOutput);
    }
    QProcess::startDetached(metadata, {QStringLiteral("-n"), routes, QStringLiteral("0"), alertRoute,
                                       QString::fromUtf8(QJsonDocument(route).toJson(QJsonDocument::Compact)), QStringLiteral("Spa:String:JSON")});
    Q_EMIT changed();
}

qreal Sound::alertVolume() const
{
    return m_alertVolume;
}

QString Sound::alertOutput() const
{
    return m_alertOutput;
}

void Sound::setAlertVolume(qreal volume)
{
    m_alertVolume = qBound(0.0, volume, 1.0);
    writeAlerts();
}

void Sound::setAlertOutput(const QString &name)
{
    m_alertOutput = name;
    writeAlerts();
}

void Sound::note(int id, const QString &key, const QVariant &value)
{
    for (QVariantList *list : {&m_outputs, &m_inputs}) {
        for (QVariant &entry : *list) {
            QVariantMap device = entry.toMap();
            if (device.value(QStringLiteral("id")).toInt() == id) {
                device.insert(key, value);
                entry = device;
            }
        }
    }
    Q_EMIT changed();
}

QVariantList Sound::outputs() const
{
    return m_outputs;
}

QVariantList Sound::inputs() const
{
    return m_inputs;
}

QString Sound::defaultOutput() const
{
    return m_defaultOutput;
}

QString Sound::defaultInput() const
{
    return m_defaultInput;
}

QVariantList Sound::themes() const
{
    return m_themes;
}

void Sound::setDefault(int id)
{
    // By name, with PipeWire's PulseAudio service: WirePlumber's tool will not make a
    // device made by software (a virtual microphone) the default, and this will.
    for (const QVariant &entry : m_outputs) {
        if (entry.toMap().value(QStringLiteral("id")).toInt() == id) {
            m_defaultOutput = entry.toMap().value(QStringLiteral("name")).toString();
            QProcess::startDetached(pulse, {QStringLiteral("set-default-sink"), m_defaultOutput});
        }
    }
    for (const QVariant &entry : m_inputs) {
        if (entry.toMap().value(QStringLiteral("id")).toInt() == id) {
            m_defaultInput = entry.toMap().value(QStringLiteral("name")).toString();
            QProcess::startDetached(pulse, {QStringLiteral("set-default-source"), m_defaultInput});
        }
    }
    // Shown chosen at once; PipeWire's word follows.
    Q_EMIT changed();
}

void Sound::setVolume(int id, qreal volume)
{
    volume = qBound(0.0, volume, 1.0);
    QProcess::startDetached(wireplumber, {QStringLiteral("set-volume"), QString::number(id), QString::number(volume, 'f', 2)});
    note(id, QStringLiteral("volume"), volume);
}

void Sound::setMuted(int id, bool muted)
{
    QProcess::startDetached(wireplumber, {QStringLiteral("set-mute"), QString::number(id), muted ? QStringLiteral("1") : QStringLiteral("0")});
    note(id, QStringLiteral("muted"), muted);
}

void Sound::playAlert(const QString &theme) const
{
    // The theme, then those it inherits from, then the freedesktop theme every other
    // falls back to.
    QStringList chain{theme};
    for (int i = 0; i < chain.size() && i < 8; ++i) {
        const QString folder = themeFolder(chain.at(i));
        if (folder.isEmpty()) {
            continue;
        }
        QSettings file(folder + QStringLiteral("/index.theme"), QSettings::IniFormat);
        file.beginGroup(QStringLiteral("Sound Theme"));
        const QStringList inherits = file.value(QStringLiteral("Inherits")).toString().split(QLatin1Char(','), Qt::SkipEmptyParts);
        for (const QString &parent : inherits) {
            if (!chain.contains(parent.trimmed())) {
                chain.append(parent.trimmed());
            }
        }
    }
    if (!chain.contains(QStringLiteral("freedesktop"))) {
        chain.append(QStringLiteral("freedesktop"));
    }

    for (const QString &name : {QStringLiteral("dialog-warning"), QStringLiteral("bell")}) {
        for (const QString &each : chain) {
            const QString folder = themeFolder(each);
            if (folder.isEmpty()) {
                continue;
            }
            for (const QString &kind : {QStringLiteral("oga"), QStringLiteral("ogg"), QStringLiteral("wav")}) {
                const QString path = QStringLiteral("%1/stereo/%2.%3").arg(folder, name, kind);
                if (QFile::exists(path)) {
                    // As an alert, so at the alert volume, through the alerts' output.
                    QProcess::startDetached(player, {QStringLiteral("--media-role"), QStringLiteral("Notification"), path});
                    return;
                }
            }
        }
    }
}

void Sound::setBalance(int id, qreal balance)
{
    balance = qBound(-1.0, balance, 1.0);
    for (const QVariant &each : std::as_const(m_outputs)) {
        const QVariantMap device = each.toMap();
        if (device.value(QStringLiteral("id")).toInt() != id || !device.value(QStringLiteral("stereo")).toBool()) {
            continue;
        }
        const double loudest = device.value(QStringLiteral("loudest")).toDouble() * fullVolume;
        const qlonglong left = qRound64(loudest * (balance > 0 ? 1 - balance : 1));
        const qlonglong right = qRound64(loudest * (balance < 0 ? 1 + balance : 1));
        // pactl, as wpctl cannot set the channels apart.
        QProcess::startDetached(pulse, {QStringLiteral("set-sink-volume"), device.value(QStringLiteral("name")).toString(), QString::number(left), QString::number(right)});
        note(id, QStringLiteral("balance"), balance);
        return;
    }
}

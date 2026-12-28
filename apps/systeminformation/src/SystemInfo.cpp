#include "SystemInfo.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTimeZone>

#include <pwd.h>
#include <sys/statvfs.h>
#include <unistd.h>

namespace
{
QString readText(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QString::fromUtf8(file.readAll()).trimmed();
}

// A tool's output, or "" when it is not installed or fails.
QString run(const QString &program, const QStringList &arguments, int timeout = 8000)
{
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        return {};
    }
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(timeout)) {
        process.kill();
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput());
}

QString size(double bytes, bool binary = false)
{
    const double unit = binary ? 1024 : 1000;
    const char *const names[] = {"bytes", "KB", "MB", "GB", "TB"};
    int i = 0;
    while (bytes >= unit && i < 4) {
        bytes /= unit;
        ++i;
    }
    return i == 0 ? QStringLiteral("%1 bytes").arg(qint64(bytes)) : QStringLiteral("%1 %2").arg(QLocale().toString(bytes, 'f', bytes < 10 ? 2 : bytes < 100 ? 1 : 0), QLatin1String(names[i]));
}

using Pairs = QVariantList;
void add(Pairs &pairs, const QString &name, const QString &value)
{
    if (!value.isEmpty()) {
        pairs << QVariant(QVariantList{name, value});
    }
}

QVariantMap pairsCategory(const QString &heading, const Pairs &pairs, const QString &note = {})
{
    QVariantMap c{{QStringLiteral("kind"), QStringLiteral("pairs")},
                  {QStringLiteral("sections"), QVariantList{QVariantMap{{QStringLiteral("heading"), heading}, {QStringLiteral("pairs"), pairs}}}}};
    if (!note.isEmpty()) {
        c.insert(QStringLiteral("note"), note);
    }
    return c;
}

QVariantMap tableCategory(const QStringList &columns, const QVariantList &rows, const QString &note = {})
{
    QVariantMap c{{QStringLiteral("kind"), QStringLiteral("table")}, {QStringLiteral("columns"), columns}, {QStringLiteral("rows"), rows}};
    if (!note.isEmpty()) {
        c.insert(QStringLiteral("note"), note);
    }
    return c;
}

QVariantMap row(const QStringList &cells, const Pairs &details)
{
    return {{QStringLiteral("cells"), cells}, {QStringLiteral("details"), details}};
}

QHash<QString, QString> osRelease()
{
    QHash<QString, QString> values;
    for (const QString &line : readText(QStringLiteral("/etc/os-release")).split(QLatin1Char('\n'))) {
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq > 0) {
            QString v = line.mid(eq + 1);
            if (v.size() >= 2 && v.startsWith(QLatin1Char('"'))) {
                v = v.mid(1, v.size() - 2);
            }
            values.insert(line.left(eq), v);
        }
    }
    return values;
}

QString dmi(const QString &name)
{
    const QString value = readText(QStringLiteral("/sys/class/dmi/id/") + name);
    // Makers fill unused fields with placeholders.
    static const QStringList empty = {QStringLiteral("To Be Filled By O.E.M."), QStringLiteral("Default string"),
                                      QStringLiteral("System Product Name"), QStringLiteral("Not Specified"), QStringLiteral("0")};
    return empty.contains(value) ? QString() : value;
}

// The vendor and device names of a PCI or USB id, from lspci's machine-readable listing.
struct PciDevice {
    QString slot, cls, vendor, device, driver;
};
QList<PciDevice> pciDevices()
{
    QList<PciDevice> devices;
    const QString out = run(QStringLiteral("lspci"), {QStringLiteral("-mm"), QStringLiteral("-k")});
    PciDevice current;
    const QRegularExpression quoted(QStringLiteral("\"([^\"]*)\""));
    for (const QString &line : out.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1Char('\t'))) {
            if (line.contains(QLatin1String("Kernel driver in use:"))) {
                devices.last().driver = line.section(QLatin1Char(':'), 1).trimmed();
            }
            continue;
        }
        if (line.trimmed().isEmpty()) {
            continue;
        }
        PciDevice d;
        d.slot = line.section(QLatin1Char(' '), 0, 0);
        QStringList fields;
        auto it = quoted.globalMatch(line);
        while (it.hasNext()) {
            fields << it.next().captured(1);
        }
        d.cls = fields.value(0);
        d.vendor = fields.value(1);
        d.device = fields.value(2);
        devices << d;
    }
    return devices;
}

// BlueZ's objects, {path: {interface: properties}}.
QVariantMap bluezObjects()
{
    QVariantMap objects;
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.bluez"), QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                                                       QStringLiteral("GetManagedObjects"));
    const QDBusMessage reply = QDBusConnection::systemBus().call(call, QDBus::Block, 3000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
        return objects;
    }
    const QDBusArgument argument = reply.arguments().first().value<QDBusArgument>();
    argument.beginMap();
    while (!argument.atEnd()) {
        argument.beginMapEntry();
        QDBusObjectPath path;
        argument >> path;
        QVariantMap interfaces;
        argument.beginMap();
        while (!argument.atEnd()) {
            argument.beginMapEntry();
            QString interface;
            QVariantMap properties;
            argument >> interface >> properties;
            interfaces.insert(interface, properties);
            argument.endMapEntry();
        }
        argument.endMap();
        argument.endMapEntry();
        objects.insert(path.path(), interfaces);
    }
    argument.endMap();
    return objects;
}

// nmcli's terse output, a list of {field: value} for each record ("-t -m multiline").
QList<QHash<QString, QString>> nmcliRecords(const QStringList &arguments)
{
    QList<QHash<QString, QString>> records;
    const QString out = run(QStringLiteral("nmcli"), QStringList{QStringLiteral("-t"), QStringLiteral("-m"), QStringLiteral("multiline")} + arguments);
    QHash<QString, QString> current;
    QString first;
    for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon < 0) {
            continue;
        }
        const QString key = line.left(colon);
        if (first.isEmpty()) {
            first = key;
        } else if (key == first && !current.isEmpty()) {
            records << current;
            current.clear();
        }
        // Repeated keys (several addresses) are joined.
        const QString value = line.mid(colon + 1).replace(QLatin1String("\\:"), QLatin1String(":"));
        current[key] = current.contains(key) ? current[key] + QStringLiteral(", ") + value : value;
    }
    if (!current.isEmpty()) {
        records << current;
    }
    return records;
}
}

SystemInfo::SystemInfo(QObject *parent)
    : QObject(parent)
{
}

QString SystemInfo::computerName() const
{
    const QString info = readText(QStringLiteral("/etc/machine-info"));
    for (const QString &line : info.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("PRETTY_HOSTNAME="))) {
            QString name = line.mid(16).trimmed();
            if (name.size() >= 2 && (name.startsWith(QLatin1Char('"')) || name.startsWith(QLatin1Char('\'')))) {
                name = name.mid(1, name.size() - 2);
            }
            if (!name.isEmpty()) {
                return name;
            }
        }
    }
    return QSysInfo::machineHostName();
}

QString SystemInfo::modelName() const
{
    QString name = dmi(QStringLiteral("product_name"));
    if (name.isEmpty()) {
        name = dmi(QStringLiteral("board_name"));
    }
    return name.isEmpty() ? QStringLiteral("Computer") : name;
}

void SystemInfo::refresh()
{
    m_cache.clear();
}

QVariantMap SystemInfo::category(const QString &id)
{
    auto it = m_cache.constFind(id);
    if (it != m_cache.constEnd()) {
        return *it;
    }
    const QVariantMap built = build(id);
    m_cache.insert(id, built);
    return built;
}

QVariantMap SystemInfo::build(const QString &id) const
{
    if (id == QLatin1String("hardware")) return hardwareOverview();
    if (id == QLatin1String("audio")) return audio();
    if (id == QLatin1String("bluetooth")) return bluetooth();
    if (id == QLatin1String("camera")) return camera();
    if (id == QLatin1String("discburning")) return discBurning();
    if (id == QLatin1String("ethernet")) return ethernet();
    if (id == QLatin1String("graphics")) return graphics();
    if (id == QLatin1String("memory")) return memory();
    if (id == QLatin1String("nvme")) return disks(QStringLiteral("nvme"));
    if (id == QLatin1String("sata")) return disks(QStringLiteral("sata"));
    if (id == QLatin1String("pci")) return pci();
    if (id == QLatin1String("power")) return power();
    if (id == QLatin1String("printers")) return printers();
    if (id == QLatin1String("storage")) return storage();
    if (id == QLatin1String("usb")) return usb();
    if (id == QLatin1String("network")) return networkOverview();
    if (id == QLatin1String("firewall")) return firewall();
    if (id == QLatin1String("locations")) return locations();
    if (id == QLatin1String("volumes")) return networkVolumes();
    if (id == QLatin1String("wifi")) return wifi();
    if (id == QLatin1String("software")) return softwareOverview();
    if (id == QLatin1String("applications")) return applications();
    if (id == QLatin1String("extensions")) return extensions();
    if (id == QLatin1String("fonts")) return fonts();
    if (id == QLatin1String("installations")) return installations();
    if (id == QLatin1String("language")) return language();
    if (id == QLatin1String("logs")) return logs();
    if (id == QLatin1String("startup")) return startupItems();
    return {};
}

QVariantMap SystemInfo::hardwareOverview() const
{
    Pairs p;
    add(p, QStringLiteral("Model Name"), modelName());
    add(p, QStringLiteral("Model Identifier"), dmi(QStringLiteral("product_version")).isEmpty() ? dmi(QStringLiteral("board_name")) : dmi(QStringLiteral("product_version")));
    add(p, QStringLiteral("Manufacturer"), dmi(QStringLiteral("sys_vendor")));
    // The processor, from /proc/cpuinfo: its name, how many packages and cores.
    const QString cpuinfo = readText(QStringLiteral("/proc/cpuinfo"));
    QString model;
    QSet<QString> packages;
    QSet<QString> cores;
    int threads = 0;
    QString package;
    for (const QString &line : cpuinfo.split(QLatin1Char('\n'))) {
        const QString key = line.section(QLatin1Char(':'), 0, 0).trimmed();
        const QString value = line.section(QLatin1Char(':'), 1).trimmed();
        if (key == QLatin1String("model name") && model.isEmpty()) {
            model = value;
        } else if (key == QLatin1String("physical id")) {
            package = value;
            packages.insert(value);
        } else if (key == QLatin1String("core id")) {
            cores.insert(package + QLatin1Char('/') + value);
        } else if (key == QLatin1String("processor")) {
            ++threads;
        }
    }
    add(p, QStringLiteral("Processor Name"), model);
    const double maxKHz = readText(QStringLiteral("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq")).toDouble();
    if (maxKHz > 0) {
        add(p, QStringLiteral("Processor Speed"), QStringLiteral("%1 GHz").arg(QLocale().toString(maxKHz / 1e6, 'f', 2)));
    }
    add(p, QStringLiteral("Number of Processors"), QString::number(std::max<qsizetype>(1, packages.size())));
    const int coreCount = cores.isEmpty() ? threads : int(cores.size());
    add(p, QStringLiteral("Total Number of Cores"), coreCount == threads ? QString::number(coreCount)
                                                                          : QStringLiteral("%1 (%2 threads)").arg(coreCount).arg(threads));
    for (const QString &level : {QStringLiteral("2"), QStringLiteral("3")}) {
        for (int index = 0; index < 5; ++index) {
            const QString base = QStringLiteral("/sys/devices/system/cpu/cpu0/cache/index%1/").arg(index);
            if (readText(base + QStringLiteral("level")) == level && readText(base + QStringLiteral("type")) != QLatin1String("Instruction")) {
                add(p, QStringLiteral("L%1 Cache").arg(level), readText(base + QStringLiteral("size")).replace(QLatin1String("K"), QLatin1String(" KB")));
                break;
            }
        }
    }
    const QString meminfo = readText(QStringLiteral("/proc/meminfo"));
    const double total = meminfo.section(QLatin1Char('\n'), 0, 0).split(QLatin1Char(' '), Qt::SkipEmptyParts).value(1).toDouble() * 1024;
    add(p, QStringLiteral("Memory"), QStringLiteral("%1 GB").arg(qRound(total / (1024.0 * 1024 * 1024))));
    add(p, QStringLiteral("System Firmware Version"), dmi(QStringLiteral("bios_version")));
    add(p, QStringLiteral("Firmware Vendor"), dmi(QStringLiteral("bios_vendor")));
    add(p, QStringLiteral("Firmware Date"), dmi(QStringLiteral("bios_date")));
    add(p, QStringLiteral("Boot Mode"), QDir(QStringLiteral("/sys/firmware/efi")).exists() ? QStringLiteral("UEFI") : QStringLiteral("Legacy BIOS"));
    const QString serial = dmi(QStringLiteral("product_serial"));
    add(p, QStringLiteral("Serial Number (system)"), serial.isEmpty() ? QStringLiteral("Only an administrator can read it") : serial);
    const QString uuid = dmi(QStringLiteral("product_uuid"));
    add(p, QStringLiteral("Hardware UUID"), uuid.isEmpty() ? QStringLiteral("Only an administrator can read it") : uuid.toUpper());
    add(p, QStringLiteral("Machine ID"), readText(QStringLiteral("/etc/machine-id")));
    return pairsCategory(QStringLiteral("Hardware Overview:"), p);
}

QVariantMap SystemInfo::audio() const
{
    QVariantList rows;
    const QDir cards(QStringLiteral("/proc/asound"));
    for (const QString &card : cards.entryList({QStringLiteral("card*")}, QDir::Dirs)) {
        const QString id = readText(cards.filePath(card) + QStringLiteral("/id"));
        Pairs d;
        add(d, QStringLiteral("Card"), card);
        add(d, QStringLiteral("Identifier"), id);
        QStringList streams;
        for (const QString &pcm : QDir(cards.filePath(card)).entryList({QStringLiteral("pcm*")}, QDir::Dirs)) {
            const QString info = readText(cards.filePath(card) + QLatin1Char('/') + pcm + QStringLiteral("/info"));
            const QString name = info.section(QStringLiteral("name: "), 1).section(QLatin1Char('\n'), 0, 0);
            streams << QStringLiteral("%1 (%2)").arg(name, pcm.endsWith(QLatin1Char('p')) ? QStringLiteral("Output") : QStringLiteral("Input"));
        }
        add(d, QStringLiteral("Devices"), streams.join(QStringLiteral(", ")));
        const QString longName = readText(QStringLiteral("/proc/asound/cards")).section(QStringLiteral("]: "), card.mid(4).toInt() + 1, card.mid(4).toInt() + 1)
                                     .section(QLatin1Char('\n'), 1, 1).trimmed();
        add(d, QStringLiteral("Description"), longName);
        rows << row({id, QString::number(streams.size())}, d);
    }
    return tableCategory({QStringLiteral("Sound Card"), QStringLiteral("Devices")}, rows,
                         rows.isEmpty() ? QStringLiteral("No sound cards were found.") : QString());
}

QVariantMap SystemInfo::bluetooth() const
{
    QVariantList rows;
    const QVariantMap objects = bluezObjects();
    for (auto it = objects.constBegin(); it != objects.constEnd(); ++it) {
        const QVariantMap interfaces = it.value().toMap();
        const QVariantMap adapter = interfaces.value(QStringLiteral("org.bluez.Adapter1")).toMap();
        const QVariantMap device = interfaces.value(QStringLiteral("org.bluez.Device1")).toMap();
        if (!adapter.isEmpty()) {
            Pairs d;
            add(d, QStringLiteral("Address"), adapter.value(QStringLiteral("Address")).toString());
            add(d, QStringLiteral("State"), adapter.value(QStringLiteral("Powered")).toBool() ? QStringLiteral("On") : QStringLiteral("Off"));
            add(d, QStringLiteral("Discoverable"), adapter.value(QStringLiteral("Discoverable")).toBool() ? QStringLiteral("Yes") : QStringLiteral("No"));
            add(d, QStringLiteral("Name"), adapter.value(QStringLiteral("Alias")).toString());
            rows << row({adapter.value(QStringLiteral("Alias")).toString(), QStringLiteral("Controller"), adapter.value(QStringLiteral("Address")).toString()}, d);
        } else if (!device.isEmpty() && device.value(QStringLiteral("Paired")).toBool()) {
            Pairs d;
            add(d, QStringLiteral("Address"), device.value(QStringLiteral("Address")).toString());
            add(d, QStringLiteral("Connected"), device.value(QStringLiteral("Connected")).toBool() ? QStringLiteral("Yes") : QStringLiteral("No"));
            add(d, QStringLiteral("Kind"), device.value(QStringLiteral("Icon")).toString());
            rows << row({device.value(QStringLiteral("Alias")).toString(), QStringLiteral("Paired Device"), device.value(QStringLiteral("Address")).toString()}, d);
        }
    }
    return tableCategory({QStringLiteral("Name"), QStringLiteral("Kind"), QStringLiteral("Address")}, rows,
                         rows.isEmpty() ? QStringLiteral("No Bluetooth controller was found.") : QString());
}

QVariantMap SystemInfo::camera() const
{
    QVariantList rows;
    const QDir video(QStringLiteral("/sys/class/video4linux"));
    for (const QString &device : video.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString name = readText(video.filePath(device) + QStringLiteral("/name"));
        Pairs d;
        add(d, QStringLiteral("Device"), QStringLiteral("/dev/") + device);
        add(d, QStringLiteral("Model"), name);
        rows << row({name, QStringLiteral("/dev/") + device}, d);
    }
    return tableCategory({QStringLiteral("Camera"), QStringLiteral("Device")}, rows,
                         rows.isEmpty() ? QStringLiteral("No video camera was found.") : QString());
}

QVariantMap SystemInfo::discBurning() const
{
    QVariantList rows;
    const QString info = readText(QStringLiteral("/proc/sys/dev/cdrom/info"));
    QHash<QString, QStringList> fields;
    for (const QString &line : info.split(QLatin1Char('\n'))) {
        const int colon = line.indexOf(QLatin1Char(':'));
        if (colon > 0) {
            fields.insert(line.left(colon).trimmed(), line.mid(colon + 1).split(QLatin1Char('\t'), Qt::SkipEmptyParts));
        }
    }
    const QStringList names = fields.value(QStringLiteral("drive name"));
    for (int i = 0; i < names.size(); ++i) {
        Pairs d;
        add(d, QStringLiteral("Device"), QStringLiteral("/dev/") + names[i]);
        const QString model = readText(QStringLiteral("/sys/block/%1/device/model").arg(names[i]));
        add(d, QStringLiteral("Model"), model);
        auto can = [&](const QString &key) {
            return fields.value(key).value(i) == QLatin1String("1") ? QStringLiteral("Yes") : QStringLiteral("No");
        };
        add(d, QStringLiteral("Reads DVD"), can(QStringLiteral("Can read DVD")));
        add(d, QStringLiteral("Writes CD-R"), can(QStringLiteral("Can write CD-R")));
        add(d, QStringLiteral("Writes DVD-R"), can(QStringLiteral("Can write DVD-R")));
        add(d, QStringLiteral("Plays Audio"), can(QStringLiteral("Can play audio")));
        rows << row({model.isEmpty() ? names[i] : model, QStringLiteral("/dev/") + names[i]}, d);
    }
    return tableCategory({QStringLiteral("Drive"), QStringLiteral("Device")}, rows,
                         rows.isEmpty() ? QStringLiteral("No disc burning device was found.") : QString());
}

QVariantMap SystemInfo::ethernet() const
{
    QVariantList rows;
    const QDir net(QStringLiteral("/sys/class/net"));
    for (const QString &interface : net.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString base = net.filePath(interface) + QLatin1Char('/');
        if (readText(base + QStringLiteral("type")) != QLatin1String("1") || QDir(base + QStringLiteral("wireless")).exists()
            || !QDir(base + QStringLiteral("device")).exists()) {
            continue;
        }
        Pairs d;
        const QString driver = QFileInfo(QFile::symLinkTarget(base + QStringLiteral("device/driver"))).fileName();
        add(d, QStringLiteral("Interface"), interface);
        add(d, QStringLiteral("MAC Address"), readText(base + QStringLiteral("address")));
        add(d, QStringLiteral("Driver"), driver);
        const QString speed = readText(base + QStringLiteral("speed"));
        add(d, QStringLiteral("Speed"), speed.toInt() > 0 ? speed + QStringLiteral(" Mb/s") : QString());
        add(d, QStringLiteral("Link"), readText(base + QStringLiteral("operstate")) == QLatin1String("up") ? QStringLiteral("Up") : QStringLiteral("Down"));
        add(d, QStringLiteral("MTU"), readText(base + QStringLiteral("mtu")));
        rows << row({interface, readText(base + QStringLiteral("address")), driver}, d);
    }
    return tableCategory({QStringLiteral("Interface"), QStringLiteral("MAC Address"), QStringLiteral("Driver")}, rows,
                         rows.isEmpty() ? QStringLiteral("No Ethernet card was found.") : QString());
}

QVariantMap SystemInfo::graphics() const
{
    QVariantList sections;
    for (const PciDevice &d : pciDevices()) {
        if (!d.cls.contains(QLatin1String("VGA")) && !d.cls.contains(QLatin1String("3D")) && !d.cls.contains(QLatin1String("Display"))) {
            continue;
        }
        Pairs p;
        add(p, QStringLiteral("Chipset Model"), d.device);
        add(p, QStringLiteral("Type"), QStringLiteral("GPU"));
        add(p, QStringLiteral("Bus"), QStringLiteral("PCIe"));
        add(p, QStringLiteral("Vendor"), d.vendor);
        add(p, QStringLiteral("Driver"), d.driver);
        add(p, QStringLiteral("Slot"), d.slot);
        sections << QVariantMap{{QStringLiteral("heading"), d.device + QLatin1Char(':')}, {QStringLiteral("pairs"), p}};
    }
    // The displays, each connector that has one.
    const QDir drm(QStringLiteral("/sys/class/drm"));
    for (const QString &connector : drm.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString base = drm.filePath(connector) + QLatin1Char('/');
        if (readText(base + QStringLiteral("status")) != QLatin1String("connected")) {
            continue;
        }
        Pairs p;
        // The display's own name, from its EDID's descriptor (tag 0xFC).
        QFile edidFile(base + QStringLiteral("edid"));
        QString name;
        if (edidFile.open(QIODevice::ReadOnly)) {
            const QByteArray edid = edidFile.readAll();
            for (int at = 54; at + 18 <= std::min<int>(edid.size(), 126); at += 18) {
                if (edid[at] == 0 && edid[at + 1] == 0 && quint8(edid[at + 3]) == 0xFC) {
                    name = QString::fromLatin1(edid.mid(at + 5, 13)).section(QLatin1Char('\n'), 0, 0).trimmed();
                }
            }
        }
        const QString mode = readText(base + QStringLiteral("modes")).section(QLatin1Char('\n'), 0, 0);
        add(p, QStringLiteral("Resolution"), mode);
        add(p, QStringLiteral("Connection Type"), connector.section(QLatin1Char('-'), 1, -1).section(QLatin1Char('-'), 0, -2));
        add(p, QStringLiteral("Connector"), connector.section(QLatin1Char('-'), 1));
        add(p, QStringLiteral("Display Asleep"), readText(base + QStringLiteral("dpms")) == QLatin1String("On") ? QStringLiteral("No") : QStringLiteral("Yes"));
        sections << QVariantMap{{QStringLiteral("heading"), (name.isEmpty() ? QStringLiteral("Display") : name) + QLatin1Char(':')}, {QStringLiteral("pairs"), p}};
    }
    return {{QStringLiteral("kind"), QStringLiteral("pairs")}, {QStringLiteral("sections"), sections}};
}

QVariantMap SystemInfo::memory() const
{
    const QString meminfo = readText(QStringLiteral("/proc/meminfo"));
    QHash<QString, double> m;
    for (const QString &line : meminfo.split(QLatin1Char('\n'))) {
        m.insert(line.section(QLatin1Char(':'), 0, 0), line.section(QLatin1Char(':'), 1).trimmed().section(QLatin1Char(' '), 0, 0).toDouble() * 1024);
    }
    Pairs p;
    add(p, QStringLiteral("Memory"), size(m.value(QStringLiteral("MemTotal")), true));
    add(p, QStringLiteral("Available"), size(m.value(QStringLiteral("MemAvailable")), true));
    add(p, QStringLiteral("Swap"), size(m.value(QStringLiteral("SwapTotal")), true));
    add(p, QStringLiteral("Huge Page Size"), size(m.value(QStringLiteral("Hugepagesize")), true));
    return pairsCategory(QStringLiteral("Memory:"), p,
                         QStringLiteral("The make, speed and slot of each memory module can only be read by an administrator."));
}

QVariantMap SystemInfo::disks(const QString &kind) const
{
    QVariantList rows;
    const QDir block(QStringLiteral("/sys/block"));
    for (const QString &disk : block.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString base = block.filePath(disk) + QLatin1Char('/');
        if (!QDir(base + QStringLiteral("device")).exists()) {
            continue;
        }
        const bool nvme = disk.startsWith(QLatin1String("nvme"));
        const bool ata = QFile::symLinkTarget(base + QStringLiteral("device")).contains(QLatin1String("/ata"));
        if ((kind == QLatin1String("nvme") && !nvme) || (kind == QLatin1String("sata") && !ata)) {
            continue;
        }
        const QString model = readText(base + QStringLiteral("device/model"));
        const double bytes = readText(base + QStringLiteral("size")).toDouble() * 512;
        Pairs d;
        add(d, QStringLiteral("Model"), model);
        add(d, QStringLiteral("Vendor"), readText(base + QStringLiteral("device/vendor")));
        add(d, QStringLiteral("Revision"), readText(base + QStringLiteral("device/rev")) + readText(base + QStringLiteral("device/firmware_rev")));
        add(d, QStringLiteral("Capacity"), size(bytes));
        add(d, QStringLiteral("Medium Type"), readText(base + QStringLiteral("queue/rotational")) == QLatin1String("1") ? QStringLiteral("Rotational") : QStringLiteral("Solid State"));
        add(d, QStringLiteral("Removable Media"), readText(base + QStringLiteral("removable")) == QLatin1String("1") ? QStringLiteral("Yes") : QStringLiteral("No"));
        add(d, QStringLiteral("BSD Name"), disk);
        add(d, QStringLiteral("Logical Block Size"), readText(base + QStringLiteral("queue/logical_block_size")));
        add(d, QStringLiteral("Serial Number"), readText(base + QStringLiteral("device/serial")));
        rows << row({model.isEmpty() ? disk : model, size(bytes), disk}, d);
    }
    return tableCategory({QStringLiteral("Disk"), QStringLiteral("Capacity"), QStringLiteral("BSD Name")}, rows,
                         rows.isEmpty() ? (kind == QLatin1String("nvme") ? QStringLiteral("No NVMExpress device was found.") : QStringLiteral("No SATA device was found."))
                                        : QString());
}

QVariantMap SystemInfo::pci() const
{
    QVariantList rows;
    for (const PciDevice &d : pciDevices()) {
        Pairs p;
        add(p, QStringLiteral("Name"), d.device);
        add(p, QStringLiteral("Type"), d.cls);
        add(p, QStringLiteral("Vendor"), d.vendor);
        add(p, QStringLiteral("Slot"), d.slot);
        add(p, QStringLiteral("Driver"), d.driver);
        rows << row({d.device, d.cls, d.vendor, d.slot}, p);
    }
    return tableCategory({QStringLiteral("Name"), QStringLiteral("Type"), QStringLiteral("Vendor"), QStringLiteral("Slot")}, rows,
                         rows.isEmpty() ? QStringLiteral("No PCI devices could be listed (lspci is not installed).") : QString());
}

QVariantMap SystemInfo::power() const
{
    QVariantList sections;
    const QDir supplies(QStringLiteral("/sys/class/power_supply"));
    for (const QString &supply : supplies.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString base = supplies.filePath(supply) + QLatin1Char('/');
        const QString type = readText(base + QStringLiteral("type"));
        Pairs p;
        if (type == QLatin1String("Battery")) {
            add(p, QStringLiteral("Manufacturer"), readText(base + QStringLiteral("manufacturer")));
            add(p, QStringLiteral("Device Name"), readText(base + QStringLiteral("model_name")));
            add(p, QStringLiteral("State of Charge (%)"), readText(base + QStringLiteral("capacity")));
            add(p, QStringLiteral("Charging"), readText(base + QStringLiteral("status")) == QLatin1String("Charging") ? QStringLiteral("Yes") : QStringLiteral("No"));
            add(p, QStringLiteral("Status"), readText(base + QStringLiteral("status")));
            add(p, QStringLiteral("Cycle Count"), readText(base + QStringLiteral("cycle_count")));
            add(p, QStringLiteral("Technology"), readText(base + QStringLiteral("technology")));
            const double full = readText(base + QStringLiteral("energy_full")).toDouble();
            const double design = readText(base + QStringLiteral("energy_full_design")).toDouble();
            if (full > 0 && design > 0) {
                add(p, QStringLiteral("Maximum Capacity"), QStringLiteral("%1%").arg(qRound(100 * full / design)));
            }
            sections << QVariantMap{{QStringLiteral("heading"), QStringLiteral("Battery Information:")}, {QStringLiteral("pairs"), p}};
        } else if (type == QLatin1String("Mains")) {
            add(p, QStringLiteral("Connected"), readText(base + QStringLiteral("online")) == QLatin1String("1") ? QStringLiteral("Yes") : QStringLiteral("No"));
            add(p, QStringLiteral("Name"), supply);
            sections << QVariantMap{{QStringLiteral("heading"), QStringLiteral("AC Charger Information:")}, {QStringLiteral("pairs"), p}};
        }
    }
    QVariantMap c{{QStringLiteral("kind"), QStringLiteral("pairs")}, {QStringLiteral("sections"), sections}};
    if (sections.isEmpty()) {
        c.insert(QStringLiteral("note"), QStringLiteral("No battery or power adapter was found."));
    }
    return c;
}

QVariantMap SystemInfo::printers() const
{
    QVariantList rows;
    const QString out = run(QStringLiteral("lpstat"), {QStringLiteral("-p")});
    const QString defaultOut = run(QStringLiteral("lpstat"), {QStringLiteral("-d")});
    const QString defaultName = defaultOut.section(QStringLiteral(": "), 1).trimmed();
    for (const QString &line : out.split(QLatin1Char('\n'))) {
        if (!line.startsWith(QLatin1String("printer "))) {
            continue;
        }
        const QString name = line.section(QLatin1Char(' '), 1, 1);
        const QString state = line.contains(QLatin1String("idle")) ? QStringLiteral("Idle") : line.contains(QLatin1String("disabled")) ? QStringLiteral("Disabled") : QStringLiteral("Printing");
        Pairs d;
        add(d, QStringLiteral("Status"), state);
        add(d, QStringLiteral("Default"), name == defaultName ? QStringLiteral("Yes") : QStringLiteral("No"));
        const QString uri = run(QStringLiteral("lpstat"), {QStringLiteral("-v"), name}).section(QStringLiteral(": "), 1).trimmed();
        add(d, QStringLiteral("URI"), uri);
        rows << row({name, state, name == defaultName ? QStringLiteral("Yes") : QStringLiteral("No")}, d);
    }
    return tableCategory({QStringLiteral("Printer"), QStringLiteral("Status"), QStringLiteral("Default")}, rows,
                         rows.isEmpty() ? QStringLiteral("No printers are set up.") : QString());
}

QVariantMap SystemInfo::storage() const
{
    QVariantList rows;
    static const QStringList real = {QStringLiteral("ext2"), QStringLiteral("ext3"), QStringLiteral("ext4"), QStringLiteral("btrfs"), QStringLiteral("xfs"),
                                     QStringLiteral("vfat"), QStringLiteral("exfat"), QStringLiteral("ntfs"), QStringLiteral("ntfs3"), QStringLiteral("fuseblk"),
                                     QStringLiteral("iso9660"), QStringLiteral("udf"), QStringLiteral("f2fs"), QStringLiteral("vboxsf")};
    QSet<QString> seen;
    for (const QString &line : readText(QStringLiteral("/proc/mounts")).split(QLatin1Char('\n'))) {
        const QStringList f = line.split(QLatin1Char(' '));
        if (f.size() < 4 || !real.contains(f[2]) || seen.contains(f[0])) {
            continue;
        }
        seen.insert(f[0]);
        const QString mount = QString(f[1]).replace(QLatin1String("\\040"), QLatin1String(" "));
        struct statvfs fs;
        if (statvfs(QFile::encodeName(mount).constData(), &fs) != 0) {
            continue;
        }
        const double capacity = double(fs.f_blocks) * fs.f_frsize;
        const double available = double(fs.f_bavail) * fs.f_frsize;
        const QString name = mount == QLatin1String("/") ? osRelease().value(QStringLiteral("NAME")) : QFileInfo(mount).fileName();
        Pairs d;
        add(d, QStringLiteral("Free"), size(available));
        add(d, QStringLiteral("Capacity"), size(capacity));
        add(d, QStringLiteral("Mount Point"), mount);
        add(d, QStringLiteral("File System"), f[2]);
        add(d, QStringLiteral("Writable"), f[3].startsWith(QLatin1String("ro")) ? QStringLiteral("No") : QStringLiteral("Yes"));
        add(d, QStringLiteral("BSD Name"), QFileInfo(f[0]).fileName());
        rows << row({name, size(capacity), size(available), f[2]}, d);
    }
    return tableCategory({QStringLiteral("Volume Name"), QStringLiteral("Capacity"), QStringLiteral("Free"), QStringLiteral("File System")}, rows);
}

QVariantMap SystemInfo::usb() const
{
    QVariantList rows;
    const QString out = run(QStringLiteral("lsusb"), {});
    const QRegularExpression line(QStringLiteral("^Bus (\\d+) Device (\\d+): ID ([0-9a-f]{4}):([0-9a-f]{4}) ?(.*)$"));
    for (const QString &text : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QRegularExpressionMatch m = line.match(text);
        if (!m.hasMatch()) {
            continue;
        }
        Pairs d;
        const QString name = m.captured(5).isEmpty() ? QStringLiteral("USB Device") : m.captured(5);
        add(d, QStringLiteral("Product ID"), QStringLiteral("0x") + m.captured(4));
        add(d, QStringLiteral("Vendor ID"), QStringLiteral("0x") + m.captured(3));
        add(d, QStringLiteral("Bus"), m.captured(1));
        add(d, QStringLiteral("Device"), m.captured(2));
        rows << row({name, QStringLiteral("%1:%2").arg(m.captured(3), m.captured(4)), m.captured(1)}, d);
    }
    return tableCategory({QStringLiteral("Device"), QStringLiteral("ID"), QStringLiteral("Bus")}, rows,
                         rows.isEmpty() ? QStringLiteral("No USB devices could be listed.") : QString());
}

QVariantMap SystemInfo::networkOverview() const
{
    QVariantList rows;
    for (const auto &record : nmcliRecords({QStringLiteral("device"), QStringLiteral("show")})) {
        const QString device = record.value(QStringLiteral("GENERAL.DEVICE"));
        const QString type = record.value(QStringLiteral("GENERAL.TYPE"));
        if (device.isEmpty() || type == QLatin1String("loopback")) {
            continue;
        }
        Pairs d;
        add(d, QStringLiteral("Type"), type);
        add(d, QStringLiteral("Hardware Address"), record.value(QStringLiteral("GENERAL.HWADDR")));
        add(d, QStringLiteral("State"), record.value(QStringLiteral("GENERAL.STATE")).section(QLatin1Char('('), 1).section(QLatin1Char(')'), 0, 0));
        add(d, QStringLiteral("Connection"), record.value(QStringLiteral("GENERAL.CONNECTION")));
        add(d, QStringLiteral("IPv4 Addresses"), record.value(QStringLiteral("IP4.ADDRESS[1]")));
        add(d, QStringLiteral("Router"), record.value(QStringLiteral("IP4.GATEWAY")));
        add(d, QStringLiteral("DNS Servers"), record.value(QStringLiteral("IP4.DNS[1]")));
        add(d, QStringLiteral("IPv6 Addresses"), record.value(QStringLiteral("IP6.ADDRESS[1]")));
        add(d, QStringLiteral("MTU"), record.value(QStringLiteral("GENERAL.MTU")));
        rows << row({device, type, record.value(QStringLiteral("GENERAL.STATE")).section(QLatin1Char('('), 1).section(QLatin1Char(')'), 0, 0)}, d);
    }
    return tableCategory({QStringLiteral("Name"), QStringLiteral("Type"), QStringLiteral("State")}, rows,
                         rows.isEmpty() ? QStringLiteral("NetworkManager lists no network interfaces.") : QString());
}

QVariantMap SystemInfo::firewall() const
{
    Pairs p;
    const QString config = readText(QStringLiteral("/etc/ufw/ufw.conf"));
    const bool on = config.contains(QRegularExpression(QStringLiteral("(?m)^ENABLED=yes")));
    add(p, QStringLiteral("Mode"), config.isEmpty() ? QStringLiteral("Not installed")
                                  : on ? QStringLiteral("Limit incoming connections to specific services and applications")
                                       : QStringLiteral("Allow all incoming connections"));
    add(p, QStringLiteral("Firewall"), on ? QStringLiteral("On") : QStringLiteral("Off"));
    const QString defaults = readText(QStringLiteral("/etc/default/ufw"));
    const QRegularExpressionMatch input = QRegularExpression(QStringLiteral("(?m)^DEFAULT_INPUT_POLICY=\"?(\\w+)")).match(defaults);
    if (input.hasMatch()) {
        add(p, QStringLiteral("Incoming Policy"), input.captured(1).toLower());
    }
    return pairsCategory(QStringLiteral("Firewall Settings:"), p);
}

QVariantMap SystemInfo::locations() const
{
    QVariantList rows;
    for (const auto &record : nmcliRecords({QStringLiteral("connection"), QStringLiteral("show")})) {
        Pairs d;
        add(d, QStringLiteral("Type"), record.value(QStringLiteral("TYPE")));
        add(d, QStringLiteral("Device"), record.value(QStringLiteral("DEVICE")));
        add(d, QStringLiteral("UUID"), record.value(QStringLiteral("UUID")));
        rows << row({record.value(QStringLiteral("NAME")), record.value(QStringLiteral("TYPE")),
                     record.value(QStringLiteral("DEVICE")).isEmpty() ? QStringLiteral("—") : record.value(QStringLiteral("DEVICE"))}, d);
    }
    return tableCategory({QStringLiteral("Connection"), QStringLiteral("Type"), QStringLiteral("Device")}, rows,
                         rows.isEmpty() ? QStringLiteral("No network connections are set up.") : QString());
}

QVariantMap SystemInfo::networkVolumes() const
{
    QVariantList rows;
    static const QStringList network = {QStringLiteral("nfs"), QStringLiteral("nfs4"), QStringLiteral("cifs"), QStringLiteral("smb3"),
                                        QStringLiteral("fuse.sshfs"), QStringLiteral("afs"), QStringLiteral("9p"), QStringLiteral("vboxsf")};
    for (const QString &line : readText(QStringLiteral("/proc/mounts")).split(QLatin1Char('\n'))) {
        const QStringList f = line.split(QLatin1Char(' '));
        if (f.size() < 3 || !network.contains(f[2])) {
            continue;
        }
        Pairs d;
        add(d, QStringLiteral("Type"), f[2]);
        add(d, QStringLiteral("Mount Point"), f[1]);
        add(d, QStringLiteral("Mounted From"), f[0]);
        rows << row({QFileInfo(f[1]).fileName(), f[2], f[0]}, d);
    }
    return tableCategory({QStringLiteral("Volume"), QStringLiteral("Type"), QStringLiteral("From")}, rows,
                         rows.isEmpty() ? QStringLiteral("No network volumes are mounted.") : QString());
}

QVariantMap SystemInfo::wifi() const
{
    QVariantList rows;
    for (const auto &record : nmcliRecords({QStringLiteral("-f"), QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY,CHAN,RATE"),
                                            QStringLiteral("device"), QStringLiteral("wifi"), QStringLiteral("list"), QStringLiteral("--rescan"), QStringLiteral("no")})) {
        Pairs d;
        add(d, QStringLiteral("Signal"), record.value(QStringLiteral("SIGNAL")) + QLatin1Char('%'));
        add(d, QStringLiteral("Security"), record.value(QStringLiteral("SECURITY")));
        add(d, QStringLiteral("Channel"), record.value(QStringLiteral("CHAN")));
        add(d, QStringLiteral("Rate"), record.value(QStringLiteral("RATE")));
        add(d, QStringLiteral("Current Network"), record.value(QStringLiteral("IN-USE")) == QLatin1String("*") ? QStringLiteral("Yes") : QStringLiteral("No"));
        rows << row({record.value(QStringLiteral("SSID")), record.value(QStringLiteral("SIGNAL")) + QLatin1Char('%'), record.value(QStringLiteral("SECURITY"))}, d);
    }
    return tableCategory({QStringLiteral("Network"), QStringLiteral("Signal"), QStringLiteral("Security")}, rows,
                         rows.isEmpty() ? QStringLiteral("No Wi-Fi networks were found, or the computer has no Wi-Fi.") : QString());
}

QVariantMap SystemInfo::softwareOverview() const
{
    const auto os = osRelease();
    Pairs p;
    const QString waveos = readText(QStringLiteral("/usr/share/waveos/VERSION"));
    add(p, QStringLiteral("System Version"), (waveos.isEmpty() ? QString() : QStringLiteral("WaveOS %1, ").arg(waveos)) + os.value(QStringLiteral("PRETTY_NAME")));
    add(p, QStringLiteral("Kernel Version"), QSysInfo::kernelType() + QLatin1Char(' ') + QSysInfo::kernelVersion());
    add(p, QStringLiteral("Architecture"), QSysInfo::currentCpuArchitecture());
    add(p, QStringLiteral("Computer Name"), computerName());
    add(p, QStringLiteral("Host Name"), QSysInfo::machineHostName());
    const passwd *pw = getpwuid(getuid());
    if (pw) {
        const QString full = QString::fromLocal8Bit(pw->pw_gecos).section(QLatin1Char(','), 0, 0);
        add(p, QStringLiteral("User Name"), full.isEmpty() ? QString::fromLocal8Bit(pw->pw_name)
                                                            : QStringLiteral("%1 (%2)").arg(full, QString::fromLocal8Bit(pw->pw_name)));
    }
    const qint64 up = qint64(readText(QStringLiteral("/proc/uptime")).section(QLatin1Char(' '), 0, 0).toDouble());
    add(p, QStringLiteral("Time since boot"), QStringLiteral("%1 days, %2 hours, %3 minutes").arg(up / 86400).arg((up / 3600) % 24).arg((up / 60) % 60));
    add(p, QStringLiteral("Desktop"), qEnvironmentVariable("XDG_CURRENT_DESKTOP") + QStringLiteral(" (") + qEnvironmentVariable("XDG_SESSION_TYPE") + QLatin1Char(')'));
    add(p, QStringLiteral("Secure Boot"), [] {
        QDir vars(QStringLiteral("/sys/firmware/efi/efivars"));
        const QStringList found = vars.entryList({QStringLiteral("SecureBoot-*")}, QDir::Files);
        if (found.isEmpty()) {
            return QStringLiteral("Not available");
        }
        QFile file(vars.filePath(found.first()));
        if (file.open(QIODevice::ReadOnly)) {
            const QByteArray data = file.readAll();
            return data.size() >= 5 && data[4] == 1 ? QStringLiteral("Enabled") : QStringLiteral("Disabled");
        }
        return QStringLiteral("Unknown");
    }());
    return pairsCategory(QStringLiteral("System Software Overview:"), p);
}

QVariantMap SystemInfo::applications() const
{
    // The apps in the launcher, each from the first folder that has its entry.
    QStringList folders = QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation);
    for (const QString &extra : {QStringLiteral("/var/lib/snapd/desktop/applications"), QStringLiteral("/var/lib/flatpak/exports/share/applications")}) {
        if (!folders.contains(extra)) {
            folders << extra;
        }
    }
    QHash<QString, bool> seen;
    QList<QPair<QString, QVariantMap>> found;
    for (const QString &folder : folders) {
        QDirIterator it(folder, {QStringLiteral("*.desktop")}, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString path = it.next();
            const QString id = path.mid(folder.size() + 1).replace(QLatin1Char('/'), QLatin1Char('-'));
            if (seen.contains(id)) {
                continue;
            }
            seen.insert(id, true);
            QSettings entry(path, QSettings::IniFormat);
            entry.beginGroup(QStringLiteral("Desktop Entry"));
            if (entry.value(QStringLiteral("Type")).toString() != QLatin1String("Application") || entry.value(QStringLiteral("NoDisplay")).toString() == QLatin1String("true")
                || entry.value(QStringLiteral("Hidden")).toString() == QLatin1String("true")) {
                continue;
            }
            const QString name = entry.value(QStringLiteral("Name")).toString();
            const QString exec = entry.value(QStringLiteral("Exec")).toString();
            const QString source = path.startsWith(QLatin1String("/var/lib/snapd")) ? QStringLiteral("Snap Store")
                                 : path.startsWith(QLatin1String("/var/lib/flatpak")) || path.contains(QLatin1String("flatpak")) ? QStringLiteral("Flathub")
                                 : exec.startsWith(QLatin1String("waveos-")) ? QStringLiteral("WaveOS") : QStringLiteral("Ubuntu");
            Pairs d;
            add(d, QStringLiteral("Obtained from"), source);
            add(d, QStringLiteral("Last Modified"), QLocale().toString(QFileInfo(path).lastModified(), QLocale::ShortFormat));
            add(d, QStringLiteral("Location"), path);
            add(d, QStringLiteral("Command"), exec);
            add(d, QStringLiteral("Kind"), entry.value(QStringLiteral("Categories")).toString().split(QLatin1Char(';'), Qt::SkipEmptyParts).join(QStringLiteral(", ")));
            found << qMakePair(name, row({name, source, QLocale().toString(QFileInfo(path).lastModified().date(), QLocale::ShortFormat)}, d));
        }
    }
    std::sort(found.begin(), found.end(), [](const auto &a, const auto &b) {
        return QString::localeAwareCompare(a.first, b.first) < 0;
    });
    QVariantList rows;
    for (const auto &f : found) {
        rows << f.second;
    }
    return tableCategory({QStringLiteral("Application Name"), QStringLiteral("Obtained from"), QStringLiteral("Last Modified")}, rows);
}

QVariantMap SystemInfo::extensions() const
{
    // The kernel's modules: the extensions of Linux.
    QVariantList rows;
    for (const QString &line : readText(QStringLiteral("/proc/modules")).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList f = line.split(QLatin1Char(' '));
        if (f.size() < 4) {
            continue;
        }
        const QString version = readText(QStringLiteral("/sys/module/%1/version").arg(f[0]));
        const QString users = f[3] == QLatin1String("-") ? QString() : QString(f[3]).remove(QRegularExpression(QStringLiteral(",$"))).replace(QLatin1Char(','), QStringLiteral(", "));
        Pairs d;
        add(d, QStringLiteral("Version"), version);
        add(d, QStringLiteral("Size"), size(f[1].toDouble(), true));
        add(d, QStringLiteral("Used By"), users);
        add(d, QStringLiteral("State"), f.value(4));
        rows << row({f[0], version.isEmpty() ? QStringLiteral("—") : version, f[2]}, d);
    }
    std::sort(rows.begin(), rows.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("cells")).toStringList().value(0) < b.toMap().value(QStringLiteral("cells")).toStringList().value(0);
    });
    return tableCategory({QStringLiteral("Extension Name"), QStringLiteral("Version"), QStringLiteral("Users")}, rows);
}

QVariantMap SystemInfo::fonts() const
{
    QVariantList rows;
    const QString out = run(QStringLiteral("fc-list"), {QStringLiteral("--format"), QStringLiteral("%{family[0]}\t%{style[0]}\t%{fontformat}\t%{file}\n")});
    QStringList lines = out.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    lines.removeDuplicates();
    std::sort(lines.begin(), lines.end(), [](const QString &a, const QString &b) {
        return QString::localeAwareCompare(a, b) < 0;
    });
    for (const QString &line : std::as_const(lines)) {
        const QStringList f = line.split(QLatin1Char('\t'));
        Pairs d;
        add(d, QStringLiteral("Family"), f.value(0));
        add(d, QStringLiteral("Style"), f.value(1));
        add(d, QStringLiteral("Kind"), f.value(2));
        add(d, QStringLiteral("Location"), f.value(3));
        rows << row({f.value(0) + QLatin1Char(' ') + f.value(1), f.value(2), QFileInfo(f.value(3)).fileName()}, d);
    }
    return tableCategory({QStringLiteral("Font Name"), QStringLiteral("Kind"), QStringLiteral("File")}, rows);
}

QVariantMap SystemInfo::installations() const
{
    // What apt installed or upgraded, newest first, from its history.
    QVariantList rows;
    const QString history = readText(QStringLiteral("/var/log/apt/history.log"));
    QString date;
    for (const QString &line : history.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("Start-Date: "))) {
            date = line.mid(12);
        } else if (line.startsWith(QLatin1String("Install: ")) || line.startsWith(QLatin1String("Upgrade: "))) {
            const bool install = line.startsWith(QLatin1String("Install"));
            // "name:arch (version), name:arch (version, newversion)"
            const QRegularExpression item(QStringLiteral("([^ ,(]+) \\(([^)]*)\\)"));
            auto it = item.globalMatch(line.section(QStringLiteral(": "), 1));
            while (it.hasNext()) {
                const auto m = it.next();
                const QString version = m.captured(2).section(QStringLiteral(", "), -1).remove(QStringLiteral("automatic")).trimmed();
                Pairs d;
                add(d, QStringLiteral("Version"), version);
                add(d, QStringLiteral("Source"), QStringLiteral("apt"));
                add(d, QStringLiteral("Install Date"), date);
                rows.prepend(row({m.captured(1).section(QLatin1Char(':'), 0, 0), version, install ? date : date + QStringLiteral(" (update)")}, d));
            }
        }
    }
    return tableCategory({QStringLiteral("Software Name"), QStringLiteral("Version"), QStringLiteral("Install Date")}, rows,
                         rows.isEmpty() ? QStringLiteral("No installations are recorded, or the record can only be read by an administrator.") : QString());
}

QVariantMap SystemInfo::language() const
{
    Pairs p;
    const QLocale locale;
    add(p, QStringLiteral("Language"), QLocale::languageToString(locale.language()));
    add(p, QStringLiteral("Region"), QLocale::territoryToString(locale.territory()));
    add(p, QStringLiteral("Locale"), qEnvironmentVariable("LANG"));
    add(p, QStringLiteral("Time Zone"), QString::fromUtf8(QTimeZone::systemTimeZoneId()));
    add(p, QStringLiteral("Uses Metric System"), locale.measurementSystem() == QLocale::MetricSystem ? QStringLiteral("Yes") : QStringLiteral("No"));
    add(p, QStringLiteral("Decimal Separator"), locale.decimalPoint());
    add(p, QStringLiteral("Date Format"), locale.dateFormat(QLocale::ShortFormat));
    add(p, QStringLiteral("Time Format"), locale.timeFormat(QLocale::ShortFormat));
    return pairsCategory(QStringLiteral("Language & Region:"), p);
}

QVariantMap SystemInfo::logs() const
{
    QVariantList rows;
    QDirIterator it(QStringLiteral("/var/log"), QDir::Files | QDir::Readable, QDirIterator::Subdirectories);
    QList<QFileInfo> files;
    while (it.hasNext()) {
        it.next();
        const QFileInfo info = it.fileInfo();
        if (info.suffix() == QLatin1String("gz") || info.fileName().contains(QRegularExpression(QStringLiteral("\\.\\d+$"))) || info.size() == 0
            || info.path().contains(QLatin1String("/journal"))) {
            continue;
        }
        files << info;
    }
    std::sort(files.begin(), files.end(), [](const QFileInfo &a, const QFileInfo &b) {
        return a.filePath() < b.filePath();
    });
    for (const QFileInfo &info : std::as_const(files)) {
        Pairs d;
        add(d, QStringLiteral("Source"), info.filePath());
        add(d, QStringLiteral("Size"), size(info.size()));
        add(d, QStringLiteral("Last Modified"), QLocale().toString(info.lastModified(), QLocale::ShortFormat));
        rows << row({info.filePath().mid(9), size(info.size()), QLocale().toString(info.lastModified(), QLocale::ShortFormat)}, d);
    }
    return tableCategory({QStringLiteral("Log Name"), QStringLiteral("Size"), QStringLiteral("Last Modified")}, rows,
                         QStringLiteral("The system's messages are in the journal: Console shows them."));
}

QVariantMap SystemInfo::startupItems() const
{
    QVariantList rows;
    QHash<QString, bool> seen;
    const QStringList folders = {QDir::homePath() + QStringLiteral("/.config/autostart"), QStringLiteral("/etc/xdg/autostart")};
    for (const QString &folder : folders) {
        for (const QFileInfo &info : QDir(folder).entryInfoList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name)) {
            if (seen.contains(info.fileName())) {
                continue;
            }
            seen.insert(info.fileName(), true);
            QSettings entry(info.filePath(), QSettings::IniFormat);
            entry.beginGroup(QStringLiteral("Desktop Entry"));
            const QString name = entry.value(QStringLiteral("Name")).toString();
            const bool hidden = entry.value(QStringLiteral("Hidden")).toString() == QLatin1String("true");
            const QString only = entry.value(QStringLiteral("OnlyShowIn")).toString();
            Pairs d;
            add(d, QStringLiteral("Command"), entry.value(QStringLiteral("Exec")).toString());
            add(d, QStringLiteral("Location"), info.filePath());
            add(d, QStringLiteral("Only In"), only);
            add(d, QStringLiteral("Enabled"), hidden ? QStringLiteral("No") : QStringLiteral("Yes"));
            rows << row({name.isEmpty() ? info.completeBaseName() : name, folder.startsWith(QDir::homePath()) ? QStringLiteral("User") : QStringLiteral("System"),
                         hidden ? QStringLiteral("No") : QStringLiteral("Yes")}, d);
        }
    }
    return tableCategory({QStringLiteral("Item"), QStringLiteral("Kind"), QStringLiteral("Enabled")}, rows);
}

QString SystemInfo::reportText(const QStringList &ids)
{
    QString text = modelName() + QStringLiteral("\n\n");
    // Each is "id|Title", as the sidebar names it.
    for (const QString &entry : ids) {
        const QString id = entry.section(QLatin1Char('|'), 0, 0);
        const QString title = entry.section(QLatin1Char('|'), 1);
        const QVariantMap c = category(id);
        if (c.isEmpty()) {
            continue;
        }
        text += QStringLiteral("%1:\n\n").arg(title.isEmpty() ? id : title);
        if (c.value(QStringLiteral("kind")) == QLatin1String("pairs")) {
            for (const QVariant &s : c.value(QStringLiteral("sections")).toList()) {
                const QVariantMap section = s.toMap();
                text += QStringLiteral("    %1\n\n").arg(section.value(QStringLiteral("heading")).toString());
                for (const QVariant &p : section.value(QStringLiteral("pairs")).toList()) {
                    const QVariantList pair = p.toList();
                    text += QStringLiteral("      %1: %2\n").arg(pair.value(0).toString(), pair.value(1).toString());
                }
                text += QLatin1Char('\n');
            }
        } else {
            for (const QVariant &r : c.value(QStringLiteral("rows")).toList()) {
                const QVariantMap rowMap = r.toMap();
                text += QStringLiteral("    %1:\n\n").arg(rowMap.value(QStringLiteral("cells")).toStringList().value(0));
                for (const QVariant &p : rowMap.value(QStringLiteral("details")).toList()) {
                    const QVariantList pair = p.toList();
                    text += QStringLiteral("      %1: %2\n").arg(pair.value(0).toString(), pair.value(1).toString());
                }
                text += QLatin1Char('\n');
            }
        }
        if (c.contains(QStringLiteral("note"))) {
            text += QStringLiteral("    %1\n\n").arg(c.value(QStringLiteral("note")).toString());
        }
    }
    return text;
}

bool SystemInfo::save(const QUrl &file, const QString &text) const
{
    QFile out(file.toLocalFile());
    return out.open(QIODevice::WriteOnly | QIODevice::Truncate) && out.write(text.toUtf8()) >= 0;
}

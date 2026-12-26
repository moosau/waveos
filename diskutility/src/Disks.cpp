#include "Disks.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusUnixFileDescriptor>
#include <QDesktopServices>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QSet>

#include <algorithm>
#include <fcntl.h>
#include <sys/statvfs.h>
#include <unistd.h>

namespace
{
const QString Service = QStringLiteral("org.freedesktop.UDisks2");
const QString Root = QStringLiteral("/org/freedesktop/UDisks2");
const QString BlockI = QStringLiteral("org.freedesktop.UDisks2.Block");
const QString DriveI = QStringLiteral("org.freedesktop.UDisks2.Drive");
const QString FilesystemI = QStringLiteral("org.freedesktop.UDisks2.Filesystem");
const QString PartitionI = QStringLiteral("org.freedesktop.UDisks2.Partition");
const QString TableI = QStringLiteral("org.freedesktop.UDisks2.PartitionTable");
const QString LoopI = QStringLiteral("org.freedesktop.UDisks2.Loop");
const QString SwapI = QStringLiteral("org.freedesktop.UDisks2.Swapspace");
constexpr qulonglong MiB = 1024 * 1024;

// The EFI system partition, which Disk Utility does not list.
const QString EfiType = QStringLiteral("c12a7328-f81f-11d2-ba4b-00a0c93ec93b");
// The partition types a new volume of each format gets, on GPT and on an MBR map.
const QString LinuxDataGpt = QStringLiteral("0fc63daf-8483-4772-8e79-3d69d8477de4");
const QString BasicDataGpt = QStringLiteral("ebd0a0a2-b9e5-4433-87c0-68b6b72699c7");

QString text(const QVariant &bytes)
{
    QByteArray b = bytes.toByteArray();
    while (b.endsWith('\0')) {
        b.chop(1);
    }
    return QString::fromLocal8Bit(b);
}

// A property that is an array (of byte strings, or of object paths) as a list of strings:
// the D-Bus reply gives them as arguments still to be read.
QVariant normalized(const QVariant &value)
{
    if (value.userType() != qMetaTypeId<QDBusArgument>()) {
        if (value.userType() == qMetaTypeId<QDBusObjectPath>()) {
            return value.value<QDBusObjectPath>().path();
        }
        return value;
    }
    const QDBusArgument argument = value.value<QDBusArgument>();
    QStringList list;
    const QString signature = argument.currentSignature();
    if (signature == QLatin1String("aay")) {
        argument.beginArray();
        while (!argument.atEnd()) {
            QByteArray bytes;
            argument >> bytes;
            list << text(bytes);
        }
        argument.endArray();
    } else if (signature == QLatin1String("ao")) {
        argument.beginArray();
        while (!argument.atEnd()) {
            QDBusObjectPath path;
            argument >> path;
            list << path.path();
        }
        argument.endArray();
    } else {
        return {};
    }
    return list;
}

// The names Disk Utility gives the formats.
QString formatName(const QString &type)
{
    static const QHash<QString, QString> names = {
        {QStringLiteral("ext4"), QStringLiteral("Linux Journaled (ext4)")},
        {QStringLiteral("ext3"), QStringLiteral("Linux Journaled (ext3)")},
        {QStringLiteral("ext2"), QStringLiteral("Linux (ext2)")},
        {QStringLiteral("vfat"), QStringLiteral("MS-DOS (FAT32)")},
        {QStringLiteral("exfat"), QStringLiteral("ExFAT")},
        {QStringLiteral("ntfs"), QStringLiteral("Windows NT File System (NTFS)")},
        {QStringLiteral("btrfs"), QStringLiteral("Btrfs")},
        {QStringLiteral("xfs"), QStringLiteral("XFS")},
        {QStringLiteral("swap"), QStringLiteral("Swap")},
        {QStringLiteral("iso9660"), QStringLiteral("ISO 9660")},
        {QStringLiteral("squashfs"), QStringLiteral("SquashFS")},
        {QStringLiteral("crypto_LUKS"), QStringLiteral("Encrypted (LUKS)")},
    };
    return names.value(type, type.isEmpty() ? QStringLiteral("Unformatted") : type);
}

QString osName()
{
    QFile file(QStringLiteral("/etc/os-release"));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QString name, pretty;
    for (const QByteArray &line : file.readAll().split('\n')) {
        const QString l = QString::fromUtf8(line);
        auto value = [&l](int at) {
            QString v = l.mid(at).trimmed();
            if (v.size() >= 2 && v.startsWith(QLatin1Char('"'))) {
                v = v.mid(1, v.size() - 2);
            }
            return v;
        };
        if (l.startsWith(QLatin1String("NAME="))) {
            name = value(5);
        } else if (l.startsWith(QLatin1String("PRETTY_NAME="))) {
            pretty = value(12);
        }
    }
    return name.isEmpty() ? pretty : name + QLatin1Char('|') + pretty;
}

const QStringList SystemMounts = {QStringLiteral("/"), QStringLiteral("/boot"), QStringLiteral("/boot/efi"), QStringLiteral("/usr"),
                                  QStringLiteral("/var"), QStringLiteral("/home")};
}

Disks::Disks(QObject *parent)
    : QObject(parent)
{
    m_refresh.setSingleShot(true);
    m_refresh.setInterval(250);
    connect(&m_refresh, &QTimer::timeout, this, &Disks::refresh);

    QDBusConnection bus = QDBusConnection::systemBus();
    bus.connect(Service, Root, QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesAdded"),
                &m_refresh, SLOT(start()));
    bus.connect(Service, Root, QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesRemoved"),
                &m_refresh, SLOT(start()));
    // Any object's properties (mounted, sizes, labels): an empty path matches them all.
    bus.connect(Service, QString(), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"),
                &m_refresh, SLOT(start()));

    // The formats Erase can make: those whose tools are installed.
    const QList<QPair<QString, QString>> offered = {
        {QStringLiteral("ext4"), QStringLiteral("Linux Journaled (ext4)")},
        {QStringLiteral("exfat"), QStringLiteral("ExFAT")},
        {QStringLiteral("vfat"), QStringLiteral("MS-DOS (FAT32)")},
        {QStringLiteral("ntfs"), QStringLiteral("Windows NT File System (NTFS)")},
    };
    for (const auto &[type, name] : offered) {
        QDBusMessage ask = QDBusMessage::createMethodCall(Service, QStringLiteral("/org/freedesktop/UDisks2/Manager"),
                                                          QStringLiteral("org.freedesktop.UDisks2.Manager"), QStringLiteral("CanFormat"));
        ask << type;
        const QDBusMessage reply = bus.call(ask, QDBus::Block, 3000);
        bool available = true;
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            const QDBusArgument answer = reply.arguments().first().value<QDBusArgument>();
            QString missing;
            answer.beginStructure();
            answer >> available >> missing;
            answer.endStructure();
        }
        m_formats << QVariantMap{{QStringLiteral("type"), type}, {QStringLiteral("name"), name}, {QStringLiteral("available"), available}};
    }
    refresh();
}

void Disks::refresh()
{
    QDBusMessage call = QDBusMessage::createMethodCall(Service, Root, QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                                                       QStringLiteral("GetManagedObjects"));
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusMessage reply = watcher->reply();
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            return;
        }
        QVariantMap objects;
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
                for (auto it = properties.begin(); it != properties.end(); ++it) {
                    it.value() = normalized(it.value());
                }
                interfaces.insert(interface, properties);
                argument.endMapEntry();
            }
            argument.endMap();
            argument.endMapEntry();
            objects.insert(path.path(), interfaces);
        }
        argument.endMap();
        rebuild(objects);
    });
}

QVariantMap Disks::object(const QString &path) const
{
    return m_objects.value(path).toMap();
}

QStringList Disks::mountPoints(const QString &path) const
{
    return object(path).value(FilesystemI).toMap().value(QStringLiteral("MountPoints")).toStringList();
}

QString Disks::blockOfDrive(const QString &drive) const
{
    // The drive's whole disk: its block that is not a partition.
    for (auto it = m_objects.constBegin(); it != m_objects.constEnd(); ++it) {
        const QVariantMap o = it.value().toMap();
        const QVariantMap block = o.value(BlockI).toMap();
        if (!block.isEmpty() && normalized(block.value(QStringLiteral("Drive"))).toString() == drive && !o.contains(PartitionI)) {
            return it.key();
        }
    }
    return {};
}

QStringList Disks::partitionsOf(const QString &block) const
{
    QList<QPair<qulonglong, QString>> found;
    for (auto it = m_objects.constBegin(); it != m_objects.constEnd(); ++it) {
        const QVariantMap partition = it.value().toMap().value(PartitionI).toMap();
        if (!partition.isEmpty() && normalized(partition.value(QStringLiteral("Table"))).toString() == block) {
            found << qMakePair(partition.value(QStringLiteral("Offset")).toULongLong(), it.key());
        }
    }
    std::sort(found.begin(), found.end());
    QStringList paths;
    for (const auto &p : found) {
        paths << p.second;
    }
    return paths;
}

bool Disks::holdsSystem(const QString &path) const
{
    // The running system's own volumes (/, /boot, /home ...) and its swap in use: Disk
    // Utility will not erase them, or the disk that has them, or take them out.
    auto system = [this](const QString &p) {
        for (const QString &mount : mountPoints(p)) {
            if (SystemMounts.contains(mount)) {
                return true;
            }
        }
        const QVariantMap swap = object(p).value(SwapI).toMap();
        return swap.value(QStringLiteral("Active")).toBool();
    };
    if (system(path)) {
        return true;
    }
    for (const QString &partition : partitionsOf(path)) {
        if (system(partition)) {
            return true;
        }
    }
    return false;
}

QString Disks::diskName(const QString &path) const
{
    const QVariantMap o = object(path);
    const QVariantMap loop = o.value(LoopI).toMap();
    if (!loop.isEmpty()) {
        const QString file = text(loop.value(QStringLiteral("BackingFile")));
        return QFileInfo(file).fileName();
    }
    const QString drivePath = normalized(o.value(BlockI).toMap().value(QStringLiteral("Drive"))).toString();
    const QVariantMap drive = object(drivePath).value(DriveI).toMap();
    QString name = (drive.value(QStringLiteral("Vendor")).toString() + QLatin1Char(' ') + drive.value(QStringLiteral("Model")).toString()).simplified();
    if (name.isEmpty()) {
        name = QFileInfo(text(o.value(BlockI).toMap().value(QStringLiteral("Device")))).fileName();
    }
    // A disk's name: its maker's name for it, and Media.
    return name + QStringLiteral(" Media");
}

QString Disks::volumeName(const QString &path) const
{
    const QVariantMap o = object(path);
    const QVariantMap block = o.value(BlockI).toMap();
    QString name = block.value(QStringLiteral("IdLabel")).toString();
    if (name.isEmpty()) {
        name = o.value(PartitionI).toMap().value(QStringLiteral("Name")).toString();
    }
    if (name.isEmpty() && mountPoints(path).contains(QStringLiteral("/"))) {
        // The system's volume, unnamed, is called after the system.
        name = osName().section(QLatin1Char('|'), 0, 0);
    }
    if (name.isEmpty()) {
        name = block.value(QStringLiteral("IdUsage")).toString() == QLatin1String("filesystem") ? QStringLiteral("Untitled")
                                                                                               : QFileInfo(text(block.value(QStringLiteral("Device")))).fileName();
    }
    return name;
}

void Disks::rebuild(const QVariantMap &objects)
{
    m_objects = objects;
    QVariantList items;
    const QStringList sections = {QStringLiteral("Internal"), QStringLiteral("External"), QStringLiteral("Disk Images")};
    QHash<QString, QVariantList> bySection;

    auto addVolumes = [this](QVariantList &list, const QString &disk, const QString &section) {
        const QStringList partitions = partitionsOf(disk);
        QStringList volumes = partitions;
        // A disk with no partition map but a file system on it is its own one volume.
        if (partitions.isEmpty() && object(disk).contains(FilesystemI)) {
            volumes << disk;
        }
        for (const QString &path : std::as_const(volumes)) {
            const QVariantMap o = object(path);
            const QVariantMap block = o.value(BlockI).toMap();
            const QVariantMap partition = o.value(PartitionI).toMap();
            if (block.value(QStringLiteral("HintIgnore")).toBool() || partition.value(QStringLiteral("IsContainer")).toBool()
                || partition.value(QStringLiteral("Type")).toString().toLower() == EfiType) {
                continue;
            }
            const QString usage = block.value(QStringLiteral("IdUsage")).toString();
            // A partition with nothing on it smaller than 64 MB is a boot loader's place.
            if (usage.isEmpty() && block.value(QStringLiteral("Size")).toULongLong() < 64 * MiB) {
                continue;
            }
            list << QVariantMap{
                {QStringLiteral("path"), path},
                {QStringLiteral("kind"), QStringLiteral("volume")},
                {QStringLiteral("section"), section},
                {QStringLiteral("name"), volumeName(path)},
                {QStringLiteral("level"), path == disk ? 1 : 1},
                {QStringLiteral("mounted"), !mountPoints(path).isEmpty() || o.value(SwapI).toMap().value(QStringLiteral("Active")).toBool()},
                {QStringLiteral("ejectable"), false},
                {QStringLiteral("system"), holdsSystem(path)},
                {QStringLiteral("parent"), disk},
            };
        }
    };

    // The drives, each with its whole disk and its volumes.
    for (auto it = m_objects.constBegin(); it != m_objects.constEnd(); ++it) {
        const QVariantMap drive = it.value().toMap().value(DriveI).toMap();
        if (drive.isEmpty()) {
            continue;
        }
        const QString disk = blockOfDrive(it.key());
        if (disk.isEmpty() || object(disk).value(BlockI).toMap().value(QStringLiteral("Size")).toULongLong() == 0) {
            continue;
        }
        const QString bus = drive.value(QStringLiteral("ConnectionBus")).toString();
        const bool external = drive.value(QStringLiteral("Removable")).toBool() || bus == QLatin1String("usb") || bus == QLatin1String("sdio")
            || bus == QLatin1String("ieee1394");
        const QString section = external ? sections[1] : sections[0];
        QVariantList &list = bySection[section];
        list << QVariantMap{
            {QStringLiteral("path"), disk},
            {QStringLiteral("kind"), QStringLiteral("disk")},
            {QStringLiteral("section"), section},
            {QStringLiteral("name"), diskName(disk)},
            {QStringLiteral("level"), 0},
            {QStringLiteral("mounted"), true},
            {QStringLiteral("ejectable"), external && (drive.value(QStringLiteral("Ejectable")).toBool() || drive.value(QStringLiteral("CanPowerOff")).toBool())},
            {QStringLiteral("system"), holdsSystem(disk)},
            {QStringLiteral("parent"), QString()},
        };
        addVolumes(list, disk, section);
    }
    // Disk images: files attached as loop devices (not the snaps' own, which are the
    // system's).
    for (auto it = m_objects.constBegin(); it != m_objects.constEnd(); ++it) {
        const QVariantMap o = it.value().toMap();
        const QVariantMap loop = o.value(LoopI).toMap();
        if (loop.isEmpty() || o.contains(PartitionI)) {
            continue;
        }
        const QString file = text(loop.value(QStringLiteral("BackingFile")));
        if (file.isEmpty() || file.startsWith(QLatin1String("/var/lib/snapd/")) || o.value(BlockI).toMap().value(QStringLiteral("Size")).toULongLong() == 0) {
            continue;
        }
        QVariantList &list = bySection[sections[2]];
        list << QVariantMap{
            {QStringLiteral("path"), it.key()},
            {QStringLiteral("kind"), QStringLiteral("disk")},
            {QStringLiteral("section"), sections[2]},
            {QStringLiteral("name"), diskName(it.key())},
            {QStringLiteral("level"), 0},
            {QStringLiteral("mounted"), true},
            {QStringLiteral("ejectable"), true},
            {QStringLiteral("system"), false},
            {QStringLiteral("parent"), QString()},
        };
        addVolumes(list, it.key(), sections[2]);
    }
    for (const QString &section : sections) {
        QVariantList list = bySection.value(section);
        // The disks in the order of their devices (sda before sdb), each with its volumes.
        items += list;
    }
    // The sidebar is drawn again only when its rows change: drawing it again under a click
    // that is coming lost the click.
    if (items != m_items) {
        m_items = items;
        Q_EMIT itemsChanged();
    }
    ++m_generation;
    Q_EMIT changed();
}

QPair<double, double> Disks::freeSpace(const QString &block) const
{
    // The largest stretch not in a partition, aligned to whole mebibytes, leaving the first
    // mebibyte and the last (where a GUID partition map keeps its copy) alone.
    const qulonglong size = object(block).value(BlockI).toMap().value(QStringLiteral("Size")).toULongLong();
    QList<QPair<qulonglong, qulonglong>> used;
    for (const QString &p : partitionsOf(block)) {
        const QVariantMap partition = object(p).value(PartitionI).toMap();
        used << qMakePair(partition.value(QStringLiteral("Offset")).toULongLong(), partition.value(QStringLiteral("Size")).toULongLong());
    }
    std::sort(used.begin(), used.end());
    qulonglong at = MiB;
    qulonglong bestStart = 0, bestSize = 0;
    const qulonglong end = size > 2 * MiB ? size - MiB : 0;
    auto consider = [&](qulonglong from, qulonglong to) {
        from = (from + MiB - 1) / MiB * MiB;
        to = to / MiB * MiB;
        if (to > from && to - from > bestSize) {
            bestStart = from;
            bestSize = to - from;
        }
    };
    for (const auto &[offset, length] : used) {
        consider(at, std::min(offset, end));
        at = std::max(at, offset + length);
    }
    consider(at, end);
    return {double(bestStart), double(bestSize)};
}

QVariantMap Disks::info(const QString &path) const
{
    QVariantMap info;
    const QVariantMap o = object(path);
    if (o.isEmpty()) {
        return info;
    }
    const QVariantMap block = o.value(BlockI).toMap();
    const QVariantMap partition = o.value(PartitionI).toMap();
    const QString device = text(block.value(QStringLiteral("PreferredDevice")).isValid() ? block.value(QStringLiteral("PreferredDevice"))
                                                                                         : block.value(QStringLiteral("Device")));
    const double size = block.value(QStringLiteral("Size")).toDouble();
    const bool isDisk = !o.contains(PartitionI) && (o.contains(TableI) || o.contains(LoopI) || !o.contains(FilesystemI)
                                                    || !normalized(block.value(QStringLiteral("Drive"))).toString().isEmpty());
    const bool wholeVolume = !o.contains(TableI) && o.contains(FilesystemI) && !o.contains(PartitionI);
    const QString drivePath = normalized(block.value(QStringLiteral("Drive"))).toString();
    const QVariantMap drive = object(drivePath).value(DriveI).toMap();
    const QVariantMap loop = o.value(LoopI).toMap();
    // A volume of a disk image: the image's loop device is its partition map's.
    const QString tablePath = normalized(o.value(PartitionI).toMap().value(QStringLiteral("Table"))).toString();
    const bool inImage = !loop.isEmpty() || object(tablePath).contains(LoopI);
    const QString bus = drive.value(QStringLiteral("ConnectionBus")).toString();
    QString connection = inImage ? QStringLiteral("Disk Image")
                       : bus == QLatin1String("usb") ? QStringLiteral("USB")
                       : bus == QLatin1String("sdio") ? QStringLiteral("Secure Digital")
                       : bus.isEmpty() ? QStringLiteral("SATA") : bus.toUpper();
    const bool system = holdsSystem(path);
    info.insert(QStringLiteral("path"), path);
    info.insert(QStringLiteral("device"), QFileInfo(device).fileName());
    info.insert(QStringLiteral("devicePath"), device);
    info.insert(QStringLiteral("capacity"), size);
    info.insert(QStringLiteral("connection"), connection);
    info.insert(QStringLiteral("system"), system);
    info.insert(QStringLiteral("readOnly"), block.value(QStringLiteral("ReadOnly")).toBool());

    if (isDisk && !wholeVolume) {
        const QString scheme = o.value(TableI).toMap().value(QStringLiteral("Type")).toString();
        const QString map = scheme == QLatin1String("gpt") ? QStringLiteral("GUID Partition Map")
                          : scheme == QLatin1String("dos") ? QStringLiteral("Master Boot Record") : QStringLiteral("None");
        const bool external = drive.value(QStringLiteral("Removable")).toBool() || bus == QLatin1String("usb");
        const QString location = !loop.isEmpty() ? QStringLiteral("Disk Image") : external ? QStringLiteral("External") : QStringLiteral("Internal");
        info.insert(QStringLiteral("kind"), QStringLiteral("disk"));
        info.insert(QStringLiteral("name"), diskName(path));
        info.insert(QStringLiteral("subtitle"), QStringLiteral("%1 %2 Physical Disk • %3").arg(connection, location, map));
        if (!loop.isEmpty()) {
            info.insert(QStringLiteral("subtitle"), QStringLiteral("Disk Image • %1").arg(map));
            info.insert(QStringLiteral("detail"), text(loop.value(QStringLiteral("BackingFile"))));
        }
        info.insert(QStringLiteral("location"), location);
        info.insert(QStringLiteral("partitionMap"), map);
        // The usage bar: each partition, and the room in none.
        QVariantList parts;
        double inPartitions = 0;
        const QStringList partitions = partitionsOf(path);
        for (const QString &p : partitions) {
            const double s = object(p).value(BlockI).toMap().value(QStringLiteral("Size")).toDouble();
            inPartitions += s;
            parts << QVariantMap{{QStringLiteral("label"), volumeName(p)}, {QStringLiteral("size"), s}};
        }
        parts << QVariantMap{{QStringLiteral("label"), QStringLiteral("Free")}, {QStringLiteral("size"), std::max(0.0, size - inPartitions)},
                             {QStringLiteral("free"), true}};
        info.insert(QStringLiteral("parts"), parts);
        info.insert(QStringLiteral("childCount"), partitions.size());
        const auto free = freeSpace(path);
        info.insert(QStringLiteral("freeSize"), free.second);
        info.insert(QStringLiteral("smart"), drive.contains(QStringLiteral("SmartSupported")) ? QStringLiteral("Not Supported") : QString());
        const QVariantMap ata = object(drivePath).value(QStringLiteral("org.freedesktop.UDisks2.Drive.Ata")).toMap();
        if (ata.value(QStringLiteral("SmartSupported")).toBool()) {
            info.insert(QStringLiteral("smart"), ata.value(QStringLiteral("SmartFailing")).toBool() ? QStringLiteral("Failing") : QStringLiteral("Verified"));
        } else {
            info.insert(QStringLiteral("smart"), QStringLiteral("Not Supported"));
        }
        info.insert(QStringLiteral("canEject"), !loop.isEmpty() || (external && (drive.value(QStringLiteral("Ejectable")).toBool() || drive.value(QStringLiteral("CanPowerOff")).toBool())));
        info.insert(QStringLiteral("canErase"), !system && !block.value(QStringLiteral("ReadOnly")).toBool());
        info.insert(QStringLiteral("canPartition"), !system && !scheme.isEmpty() && free.second >= 8 * MiB);
        info.insert(QStringLiteral("scheme"), scheme);
        return info;
    }

    // A volume.
    const QString type = block.value(QStringLiteral("IdType")).toString();
    const QStringList mounts = mountPoints(path);
    const bool swapActive = o.value(SwapI).toMap().value(QStringLiteral("Active")).toBool();
    info.insert(QStringLiteral("kind"), QStringLiteral("volume"));
    info.insert(QStringLiteral("name"), volumeName(path));
    info.insert(QStringLiteral("format"), formatName(type));
    info.insert(QStringLiteral("type"), type);
    info.insert(QStringLiteral("subtitle"), (type.isEmpty() ? QStringLiteral("Unformatted") : formatName(type) + QStringLiteral(" Volume")));
    if (mounts.contains(QStringLiteral("/"))) {
        info.insert(QStringLiteral("detail"), osName().section(QLatin1Char('|'), 1));
    }
    info.insert(QStringLiteral("label"), block.value(QStringLiteral("IdLabel")).toString());
    info.insert(QStringLiteral("uuid"), block.value(QStringLiteral("IdUUID")).toString());
    info.insert(QStringLiteral("mountPoint"), mounts.value(0));
    info.insert(QStringLiteral("mounted"), !mounts.isEmpty() || swapActive);
    info.insert(QStringLiteral("partitionType"), partition.value(QStringLiteral("Type")).toString());
    info.insert(QStringLiteral("partitionNumber"), partition.value(QStringLiteral("Number")).toUInt());
    const QString table = normalized(partition.value(QStringLiteral("Table"))).toString();
    info.insert(QStringLiteral("parent"), table);
    double used = -1, available = -1;
    if (!mounts.isEmpty()) {
        struct statvfs fs;
        if (statvfs(QFile::encodeName(mounts.first()).constData(), &fs) == 0) {
            const double total = double(fs.f_blocks) * fs.f_frsize;
            available = double(fs.f_bavail) * fs.f_frsize;
            used = total - double(fs.f_bfree) * fs.f_frsize;
            info.insert(QStringLiteral("fsSize"), total);
        }
    }
    info.insert(QStringLiteral("used"), used);
    info.insert(QStringLiteral("available"), available);
    QVariantList parts;
    if (used >= 0) {
        parts << QVariantMap{{QStringLiteral("label"), QStringLiteral("Used")}, {QStringLiteral("size"), used}};
        parts << QVariantMap{{QStringLiteral("label"), QStringLiteral("Free")}, {QStringLiteral("size"), available}, {QStringLiteral("free"), true}};
    }
    info.insert(QStringLiteral("parts"), parts);
    const bool filesystem = o.contains(FilesystemI);
    info.insert(QStringLiteral("canMount"), filesystem && mounts.isEmpty());
    info.insert(QStringLiteral("canUnmount"), filesystem && !mounts.isEmpty() && !system);
    info.insert(QStringLiteral("canCheck"), filesystem && !system);
    info.insert(QStringLiteral("canErase"), !system && !block.value(QStringLiteral("ReadOnly")).toBool());
    info.insert(QStringLiteral("canDelete"), !system && o.contains(PartitionI));
    info.insert(QStringLiteral("canEject"), false);
    info.insert(QStringLiteral("canPartition"), false);
    return info;
}

void Disks::call(const QString &operation, const QString &path, const QString &interface, const QString &method,
                 const QVariantList &arguments, int timeout)
{
    QDBusMessage message = QDBusMessage::createMethodCall(Service, path, interface, method);
    message.setArguments(arguments);
    // polkit may ask for the administrator's password: UDisks waits for it.
    message.setInteractiveAuthorizationAllowed(true);
    ++m_busy;
    Q_EMIT busyChanged();
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message, timeout), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, operation, path] {
        watcher->deleteLater();
        --m_busy;
        Q_EMIT busyChanged();
        const QDBusMessage reply = watcher->reply();
        if (reply.type() == QDBusMessage::ErrorMessage) {
            QString error = reply.errorMessage();
            // polkit's refusal when the password was not given needs no alert.
            if (reply.errorName() == QLatin1String("org.freedesktop.UDisks2.Error.NotAuthorizedDismissed")) {
                error.clear();
            }
            Q_EMIT finished(operation, path, false, error);
        } else {
            QString answer;
            if (!reply.arguments().isEmpty()) {
                const QVariant first = reply.arguments().first();
                answer = first.typeId() == QMetaType::Bool ? (first.toBool() ? QStringLiteral("true") : QStringLiteral("false"))
                                                           : normalized(first).toString();
            }
            Q_EMIT finished(operation, path, true, answer);
        }
        m_refresh.start();
    });
}

void Disks::mount(const QString &path)
{
    call(QStringLiteral("mount"), path, FilesystemI, QStringLiteral("Mount"), {QVariantMap()});
}

void Disks::unmount(const QString &path)
{
    call(QStringLiteral("unmount"), path, FilesystemI, QStringLiteral("Unmount"), {QVariantMap()});
}

void Disks::eject(const QString &path)
{
    // Its volumes unmounted first, then the disk image detached, or the drive ejected (or
    // powered off, a USB stick that cannot eject).
    for (const QString &volume : partitionsOf(path) << path) {
        if (!mountPoints(volume).isEmpty()) {
            QDBusMessage m = QDBusMessage::createMethodCall(Service, volume, FilesystemI, QStringLiteral("Unmount"));
            m.setArguments({QVariantMap()});
            m.setInteractiveAuthorizationAllowed(true);
            const QDBusMessage reply = QDBusConnection::systemBus().call(m, QDBus::Block, 60000);
            if (reply.type() == QDBusMessage::ErrorMessage) {
                Q_EMIT finished(QStringLiteral("eject"), path, false, reply.errorMessage());
                return;
            }
        }
    }
    const QVariantMap o = object(path);
    if (o.contains(LoopI)) {
        call(QStringLiteral("eject"), path, LoopI, QStringLiteral("Delete"), {QVariantMap()});
        return;
    }
    const QString drivePath = normalized(o.value(BlockI).toMap().value(QStringLiteral("Drive"))).toString();
    const QVariantMap drive = object(drivePath).value(DriveI).toMap();
    if (drive.value(QStringLiteral("Ejectable")).toBool()) {
        call(QStringLiteral("eject"), drivePath, DriveI, QStringLiteral("Eject"), {QVariantMap()});
    } else {
        call(QStringLiteral("eject"), drivePath, DriveI, QStringLiteral("PowerOff"), {QVariantMap()});
    }
}

void Disks::check(const QString &path)
{
    call(QStringLiteral("check"), path, FilesystemI, QStringLiteral("Check"), {QVariantMap()});
}

void Disks::repair(const QString &path)
{
    call(QStringLiteral("repair"), path, FilesystemI, QStringLiteral("Repair"), {QVariantMap()});
}

namespace
{
QString partitionTypeFor(const QString &scheme, const QString &format)
{
    const bool linuxFormat = format.startsWith(QLatin1String("ext")) || format == QLatin1String("btrfs") || format == QLatin1String("xfs");
    if (scheme == QLatin1String("gpt")) {
        return linuxFormat ? LinuxDataGpt : BasicDataGpt;
    }
    if (scheme == QLatin1String("dos")) {
        return linuxFormat ? QStringLiteral("0x83") : format == QLatin1String("vfat") ? QStringLiteral("0x0c") : QStringLiteral("0x07");
    }
    return {};
}

QVariantMap formatOptions(const QString &name, const QString &type)
{
    QVariantMap options;
    // FAT keeps its names in capitals, of at most 11 letters.
    QString label = name;
    if (type == QLatin1String("vfat")) {
        label = label.toUpper().left(11);
    }
    if (!label.isEmpty()) {
        options.insert(QStringLiteral("label"), label);
    }
    // The volume belongs to the user who made it.
    options.insert(QStringLiteral("take-ownership"), true);
    return options;
}
}

void Disks::erase(const QString &path, const QString &name, const QString &type, const QString &scheme)
{
    if (holdsSystem(path)) {
        Q_EMIT finished(QStringLiteral("erase"), path, false, QStringLiteral("The disk the system is running from can't be erased."));
        return;
    }
    const QVariantMap o = object(path);
    const bool wholeDisk = !o.contains(PartitionI) && !scheme.isEmpty();
    if (!wholeDisk) {
        QVariantMap options = formatOptions(name, type);
        options.insert(QStringLiteral("update-partition-type"), true);
        call(QStringLiteral("erase"), path, BlockI, QStringLiteral("Format"), {type, options});
        return;
    }
    // A whole disk: a new partition map, then one volume filling it.
    QDBusMessage message = QDBusMessage::createMethodCall(Service, path, BlockI, QStringLiteral("Format"));
    message.setArguments({scheme, QVariantMap()});
    message.setInteractiveAuthorizationAllowed(true);
    ++m_busy;
    Q_EMIT busyChanged();
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(message, 10 * 60 * 1000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, path, name, type, scheme] {
        watcher->deleteLater();
        --m_busy;
        Q_EMIT busyChanged();
        const QDBusMessage reply = watcher->reply();
        if (reply.type() == QDBusMessage::ErrorMessage) {
            Q_EMIT finished(QStringLiteral("erase"), path, false,
                            reply.errorName() == QLatin1String("org.freedesktop.UDisks2.Error.NotAuthorizedDismissed") ? QString() : reply.errorMessage());
            return;
        }
        call(QStringLiteral("erase"), path, TableI, QStringLiteral("CreatePartitionAndFormat"),
             {QVariant::fromValue(qulonglong(MiB)), QVariant::fromValue(qulonglong(0)), partitionTypeFor(scheme, type), QString(),
              QVariantMap(), type, formatOptions(name, type)});
    });
}

void Disks::addPartition(const QString &disk, const QString &name, const QString &type, double sizeBytes)
{
    if (holdsSystem(disk)) {
        Q_EMIT finished(QStringLiteral("partition"), disk, false, QStringLiteral("The disk the system is running from can't be partitioned here."));
        return;
    }
    const auto free = freeSpace(disk);
    if (free.second < 8 * MiB) {
        Q_EMIT finished(QStringLiteral("partition"), disk, false, QStringLiteral("There is no free space on the disk."));
        return;
    }
    qulonglong size = sizeBytes <= 0 ? qulonglong(free.second) : std::min(qulonglong(sizeBytes) / MiB * MiB, qulonglong(free.second));
    const QString scheme = object(disk).value(TableI).toMap().value(QStringLiteral("Type")).toString();
    call(QStringLiteral("partition"), disk, TableI, QStringLiteral("CreatePartitionAndFormat"),
         {QVariant::fromValue(qulonglong(free.first)), QVariant::fromValue(size), partitionTypeFor(scheme, type), QString(),
          QVariantMap(), type, formatOptions(name, type)});
}

void Disks::deletePartition(const QString &path)
{
    if (holdsSystem(path)) {
        Q_EMIT finished(QStringLiteral("delete"), path, false, QStringLiteral("A volume of the running system can't be deleted."));
        return;
    }
    if (!mountPoints(path).isEmpty()) {
        QDBusMessage m = QDBusMessage::createMethodCall(Service, path, FilesystemI, QStringLiteral("Unmount"));
        m.setArguments({QVariantMap()});
        m.setInteractiveAuthorizationAllowed(true);
        const QDBusMessage reply = QDBusConnection::systemBus().call(m, QDBus::Block, 60000);
        if (reply.type() == QDBusMessage::ErrorMessage) {
            Q_EMIT finished(QStringLiteral("delete"), path, false, reply.errorMessage());
            return;
        }
    }
    call(QStringLiteral("delete"), path, PartitionI, QStringLiteral("Delete"), {QVariantMap()});
}

void Disks::openImage(const QUrl &file)
{
    const QString path = file.toLocalFile();
    const int fd = ::open(QFile::encodeName(path).constData(), O_RDWR | O_CLOEXEC);
    const int descriptor = fd >= 0 ? fd : ::open(QFile::encodeName(path).constData(), O_RDONLY | O_CLOEXEC);
    if (descriptor < 0) {
        Q_EMIT finished(QStringLiteral("open"), path, false, QStringLiteral("The disk image can't be opened."));
        return;
    }
    QVariantMap options;
    if (fd < 0) {
        options.insert(QStringLiteral("read-only"), true);
    }
    call(QStringLiteral("open"), QStringLiteral("/org/freedesktop/UDisks2/Manager"), QStringLiteral("org.freedesktop.UDisks2.Manager"),
         QStringLiteral("LoopSetup"), {QVariant::fromValue(QDBusUnixFileDescriptor(descriptor)), options});
    ::close(descriptor);
}

void Disks::reveal(const QString &path)
{
    const QStringList mounts = mountPoints(path);
    if (!mounts.isEmpty()) {
        QDesktopServices::openUrl(QUrl::fromLocalFile(mounts.first()));
    }
}

#pragma once

#include <QDBusObjectPath>
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

// The computer's disks and their volumes, as Disk Utility lists them, from UDisks2 (the
// system's disk service, on the system bus): each drive with its partitions, disk images
// attached as loop devices, and for each what Disk Utility shows (its name, kind, size,
// what is used and free, where it is mounted). Everything Disk Utility does to them is
// asked of UDisks, which asks polkit whether it may: mounting and unmounting, ejecting,
// First Aid (checking a file system, and repairing it), erasing (a new file system, or a
// new partition map on a whole disk), adding and deleting partitions, and opening a disk
// image. Each answer comes back as finished().
class Disks : public QObject
{
    Q_OBJECT
    // The sidebar's rows, in order: [{path, kind ("disk" or "volume"), section ("Internal",
    // "External", "Disk Images"), name, level, mounted, ejectable, system}].
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
    // The formats Erase offers, with whether each can be made here: [{name, type, available}].
    Q_PROPERTY(QVariantList formats READ formats NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // Counts each new look at the disks: what is shown of one is read again when it changes.
    Q_PROPERTY(int generation READ generation NOTIFY changed)

public:
    explicit Disks(QObject *parent = nullptr);

    QVariantList items() const { return m_items; }
    QVariantList formats() const { return m_formats; }
    bool busy() const { return m_busy > 0; }
    int generation() const { return m_generation; }

    // Everything the window shows of a disk or volume: name, kind, capacity, used, free,
    // mount point, device, the parts of its usage bar, and what can be done to it.
    Q_INVOKABLE QVariantMap info(const QString &path) const;

    Q_INVOKABLE void mount(const QString &path);
    Q_INVOKABLE void unmount(const QString &path);
    // A removable disk, or a disk image, out: its volumes unmounted first.
    Q_INVOKABLE void eject(const QString &path);
    // First Aid: checks the volume's file system, and repairs it if asked.
    Q_INVOKABLE void check(const QString &path);
    Q_INVOKABLE void repair(const QString &path);
    // Erase: a volume gets a new, empty file system of the format named; a whole disk a new
    // partition map ("gpt" or "dos") with one volume of that format filling it.
    Q_INVOKABLE void erase(const QString &path, const QString &name, const QString &type, const QString &scheme);
    // A new volume in the largest free space of a disk; sizeBytes 0 takes all of it.
    Q_INVOKABLE void addPartition(const QString &disk, const QString &name, const QString &type, double sizeBytes);
    Q_INVOKABLE void deletePartition(const QString &path);
    // File > Open Disk Image: the file attached as a disk.
    Q_INVOKABLE void openImage(const QUrl &file);
    // Opens a mounted volume in the file manager.
    Q_INVOKABLE void reveal(const QString &path);

Q_SIGNALS:
    void changed();
    // The sidebar's rows changed (not only something shown of one).
    void itemsChanged();
    void busyChanged();
    // An operation's answer: what was done, to what, whether it worked, and what went
    // wrong (or, for First Aid, what it found).
    void finished(const QString &operation, const QString &path, bool ok, const QString &message);

private:
    void refresh();
    void rebuild(const QVariantMap &objects);
    void call(const QString &operation, const QString &path, const QString &interface, const QString &method,
              const QVariantList &arguments, int timeout = 10 * 60 * 1000);
    QVariantMap object(const QString &path) const;
    QString volumeName(const QString &path) const;
    QString diskName(const QString &path) const;
    QString blockOfDrive(const QString &drive) const;
    QStringList partitionsOf(const QString &block) const;
    bool holdsSystem(const QString &path) const;
    QStringList mountPoints(const QString &path) const;
    QPair<double, double> freeSpace(const QString &block) const;

    // Each object's interfaces and their properties: {path: {interface: {property: value}}}.
    QVariantMap m_objects;
    QVariantList m_items;
    QVariantList m_formats;
    QTimer m_refresh;
    int m_busy = 0;
    int m_generation = 0;
};

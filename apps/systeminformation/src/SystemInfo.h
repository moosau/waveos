#pragma once

#include <QHash>
#include <QObject>
#include <QUrl>
#include <QVariantMap>

// What System Information shows of the computer, a category at a time, read when it is
// first shown (and again on Refresh): its hardware from the kernel's own accounts (/sys,
// /proc) and the tools that list buses (lspci, lsusb), its network from NetworkManager, its
// Bluetooth from BlueZ, and its software from the system's files. Nothing needs the
// administrator; what only the administrator may read (serial numbers, memory modules) says
// so.
//
// A category is {title, kind, ...}: "pairs" has `sections`, each {heading, pairs: [[name,
// value]]}; "table" has `columns` and `rows`, each {cells: [...], details: [[name, value]]},
// a row's details shown under the table when it is chosen. Either may have a `note`.
class SystemInfo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString computerName READ computerName CONSTANT)
    Q_PROPERTY(QString modelName READ modelName CONSTANT)

public:
    explicit SystemInfo(QObject *parent = nullptr);

    QString computerName() const;
    QString modelName() const;

    Q_INVOKABLE QVariantMap category(const QString &id);
    Q_INVOKABLE void refresh();
    // The whole report, every category, as text (File > Save).
    Q_INVOKABLE QString reportText(const QStringList &ids);
    Q_INVOKABLE bool save(const QUrl &file, const QString &text) const;

private:
    QVariantMap build(const QString &id) const;
    QVariantMap hardwareOverview() const;
    QVariantMap audio() const;
    QVariantMap bluetooth() const;
    QVariantMap camera() const;
    QVariantMap discBurning() const;
    QVariantMap ethernet() const;
    QVariantMap graphics() const;
    QVariantMap memory() const;
    QVariantMap disks(const QString &kind) const;
    QVariantMap pci() const;
    QVariantMap power() const;
    QVariantMap printers() const;
    QVariantMap storage() const;
    QVariantMap usb() const;
    QVariantMap networkOverview() const;
    QVariantMap firewall() const;
    QVariantMap locations() const;
    QVariantMap networkVolumes() const;
    QVariantMap wifi() const;
    QVariantMap softwareOverview() const;
    QVariantMap applications() const;
    QVariantMap extensions() const;
    QVariantMap fonts() const;
    QVariantMap installations() const;
    QVariantMap language() const;
    QVariantMap logs() const;
    QVariantMap startupItems() const;

    QHash<QString, QVariantMap> m_cache;
};

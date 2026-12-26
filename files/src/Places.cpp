#include "Places.h"

#include <KFilePlacesModel>

#include <QDir>
#include <QIcon>
#include <QUrl>

Places::Places(QObject *parent)
    : QObject(parent)
    , m_places(new KFilePlacesModel(this))
{
    connect(m_places, &QAbstractItemModel::rowsInserted, this, &Places::update);
    connect(m_places, &QAbstractItemModel::rowsRemoved, this, &Places::update);
    connect(m_places, &QAbstractItemModel::dataChanged, this, &Places::update);
    connect(m_places, &QAbstractItemModel::modelReset, this, &Places::update);
    connect(m_places, &KFilePlacesModel::setupDone, this, [this](const QModelIndex &index, bool success) {
        if (success) {
            Q_EMIT ready(m_places->url(index).toString());
        }
    });
    connect(m_places, &KFilePlacesModel::errorMessage, this, &Places::failed);
    update();
}

QVariantList Places::locations() const
{
    return m_locations;
}

void Places::update()
{
    QVariantList list;
    // The account's home folder, first among the locations as WaveOS's Files has it.
    list.append(QVariantMap{
        {QStringLiteral("title"), QDir(QDir::homePath()).dirName()},
        {QStringLiteral("url"), QUrl::fromLocalFile(QDir::homePath()).toString()},
        {QStringLiteral("symbol"), QStringLiteral("house")},
        {QStringLiteral("index"), -1},
        {QStringLiteral("ejectable"), false},
        {QStringLiteral("setupNeeded"), false},
    });
    // This computer's own disk, named after the system.
    list.append(QVariantMap{
        {QStringLiteral("title"), QStringLiteral("WaveOS")},
        {QStringLiteral("url"), QStringLiteral("file:///")},
        {QStringLiteral("symbol"), QStringLiteral("internaldrive")},
        {QStringLiteral("index"), -1},
        {QStringLiteral("ejectable"), false},
        {QStringLiteral("setupNeeded"), false},
    });
    for (int row = 0; row < m_places->rowCount(); ++row) {
        const QModelIndex index = m_places->index(row, 0);
        const KFilePlacesModel::GroupType group = m_places->groupType(index);
        if (group != KFilePlacesModel::DevicesType && group != KFilePlacesModel::RemovableDevicesType) {
            continue;
        }
        if (m_places->isHidden(index)) {
            continue;
        }
        const QUrl url = m_places->url(index);
        const QString path = url.toLocalFile();
        // The system's own partitions are not places to keep files.
        if (path == QLatin1String("/") || path.startsWith(QLatin1String("/boot")) || path.startsWith(QLatin1String("/snap"))
            || path.startsWith(QLatin1String("/var/snap")) || path.startsWith(QLatin1String("/efi"))) {
            continue;
        }
        const QString icon = m_places->icon(index).name();
        QString symbol = QStringLiteral("internaldrive");
        if (icon.contains(QLatin1String("optical")) || icon.contains(QLatin1String("cdrom"))) {
            symbol = QStringLiteral("opticaldisc");
        } else if (group == KFilePlacesModel::RemovableDevicesType || icon.contains(QLatin1String("removable"))
                   || icon.contains(QLatin1String("usb")) || icon.contains(QLatin1String("phone"))) {
            symbol = QStringLiteral("externaldrive");
        }
        list.append(QVariantMap{
            {QStringLiteral("title"), m_places->text(index)},
            {QStringLiteral("url"), url.toString()},
            {QStringLiteral("symbol"), symbol},
            {QStringLiteral("index"), row},
            {QStringLiteral("ejectable"), index.data(KFilePlacesModel::EjectAllowedRole).toBool()
                                              || index.data(KFilePlacesModel::TeardownAllowedRole).toBool()},
            {QStringLiteral("setupNeeded"), m_places->setupNeeded(index)},
        });
    }
    list.append(QVariantMap{
        {QStringLiteral("title"), QStringLiteral("Network")},
        {QStringLiteral("url"), QStringLiteral("remote:/")},
        {QStringLiteral("symbol"), QStringLiteral("network")},
        {QStringLiteral("index"), -1},
        {QStringLiteral("ejectable"), false},
        {QStringLiteral("setupNeeded"), false},
    });
    // And the Trash, last, as WaveOS's Files lists it.
    list.append(QVariantMap{
        {QStringLiteral("title"), QStringLiteral("Trash")},
        {QStringLiteral("url"), QStringLiteral("trash:/")},
        {QStringLiteral("symbol"), QStringLiteral("trash")},
        {QStringLiteral("index"), -1},
        {QStringLiteral("ejectable"), false},
        {QStringLiteral("setupNeeded"), false},
    });
    if (list != m_locations) {
        m_locations = list;
        Q_EMIT locationsChanged();
    }
}

void Places::open(int index)
{
    const QModelIndex at = m_places->index(index, 0);
    if (!at.isValid()) {
        return;
    }
    if (m_places->setupNeeded(at)) {
        m_places->requestSetup(at);
    } else {
        Q_EMIT ready(m_places->url(at).toString());
    }
}

void Places::eject(int index)
{
    const QModelIndex at = m_places->index(index, 0);
    if (!at.isValid()) {
        return;
    }
    if (at.data(KFilePlacesModel::EjectAllowedRole).toBool()) {
        m_places->requestEject(at);
    } else {
        m_places->requestTeardown(at);
    }
}

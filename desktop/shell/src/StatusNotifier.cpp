#include "StatusNotifier.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDir>
#include <QFileInfo>
#include <QIcon>
#include <QMutexLocker>
#include <QPainter>
#include <QtEndian>

#include <algorithm>
#include <cstdlib>
#include <vector>

namespace
{
const QString watcherService = QStringLiteral("org.kde.StatusNotifierWatcher");
const QString watcherPath = QStringLiteral("/StatusNotifierWatcher");
const QString watcherInterface = QStringLiteral("org.kde.StatusNotifierWatcher");
// Most apps publish their items under KDE's name for the interface, some under the
// freedesktop one.
const QString kdeItem = QStringLiteral("org.kde.StatusNotifierItem");
const QString freedesktopItem = QStringLiteral("org.freedesktop.StatusNotifierItem");
const QString properties = QStringLiteral("org.freedesktop.DBus.Properties");
// The side the pictures are kept at: twice the largest the bar draws them, for a screen
// at twice the scale.
const int keptSide = 64;

// "org.kde.StatusNotifierItem-1234-1/StatusNotifierItem", or ":1.234/org/ayatana/..." from
// some apps, or the bare service, whose item is then at the usual path.
void split(const QString &name, QString *service, QString *path)
{
    const int slash = name.indexOf(QLatin1Char('/'));
    if (slash < 0) {
        *service = name;
        *path = QStringLiteral("/StatusNotifierItem");
    } else {
        *service = name.left(slash);
        *path = name.mid(slash);
    }
}

// The largest of the pictures an item sends as pixels, a(iiay): ARGB32 in network order.
QImage largestPixmap(const QVariant &value)
{
    if (!value.canConvert<QDBusArgument>()) {
        return {};
    }
    const QDBusArgument argument = value.value<QDBusArgument>();
    QImage best;
    argument.beginArray();
    while (!argument.atEnd()) {
        int width = 0;
        int height = 0;
        QByteArray bytes;
        argument.beginStructure();
        argument >> width >> height >> bytes;
        argument.endStructure();
        if (width <= 0 || height <= 0 || bytes.size() < width * height * 4 || width * height <= best.width() * best.height()) {
            continue;
        }
        QImage image(width, height, QImage::Format_ARGB32);
        const quint32 *from = reinterpret_cast<const quint32 *>(bytes.constData());
        for (int y = 0; y < height; ++y) {
            quint32 *to = reinterpret_cast<quint32 *>(image.scanLine(y));
            for (int x = 0; x < width; ++x) {
                to[x] = qFromBigEndian(from[y * width + x]);
            }
        }
        best = image;
    }
    argument.endArray();
    return best;
}

// An icon by its name: from the folder the item names, where it has one of its own (an
// app's icons that are not in the system's theme), else from the theme.
QImage namedIcon(const QString &name, const QString &themePath)
{
    if (name.isEmpty()) {
        return {};
    }
    QIcon icon;
    if (QFileInfo(name).isAbsolute() && QFileInfo::exists(name)) {
        icon = QIcon(name);
    } else if (!themePath.isEmpty()) {
        // Either the icons themselves, or a theme laid out in sizes.
        static const QStringList kinds{QStringLiteral(".svg"), QStringLiteral(".png"), QStringLiteral(".xpm")};
        for (const QString &kind : kinds) {
            if (QFileInfo::exists(themePath + QLatin1Char('/') + name + kind)) {
                icon = QIcon(themePath + QLatin1Char('/') + name + kind);
                break;
            }
        }
        if (icon.isNull()) {
            QStringList searched = QIcon::themeSearchPaths();
            if (!searched.contains(themePath)) {
                QIcon::setThemeSearchPaths(searched << themePath);
            }
        }
    }
    if (icon.isNull()) {
        icon = QIcon::fromTheme(name);
    }
    if (icon.isNull()) {
        return {};
    }
    return icon.pixmap(QSize(keptSide, keptSide)).toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied);
}

// An icon is in one colour when everything drawn in it is grey (black, white or between):
// a symbolic icon, or one an app made to be tinted. WaveOS draws such a "template" image in
// the menu bar's own colour.
bool inOneColour(const QImage &image)
{
    int drawn = 0;
    const QImage straight = image.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < straight.height(); ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(straight.constScanLine(y));
        for (int x = 0; x < straight.width(); ++x) {
            if (qAlpha(row[x]) < 40) {
                continue;
            }
            const int r = qRed(row[x]);
            const int g = qGreen(row[x]);
            const int b = qBlue(row[x]);
            if (std::max({r, g, b}) - std::min({r, g, b}) > 28) {
                return false;
            }
            ++drawn;
        }
    }
    return drawn > 0;
}

// How far a pixel is from grey, 0 to 1: a sign's, or one where a sign's edge meets the drawing.
qreal colourOf(QRgb pixel)
{
    const int r = qRed(pixel);
    const int g = qGreen(pixel);
    const int b = qBlue(pixel);
    return std::clamp((std::max({r, g, b}) - std::min({r, g, b}) - 28) / 60.0, 0.0, 1.0);
}

// An icon drawn in one grey with a small sign in colour on it, as KDE's of updates with its blue
// dot: the drawing is a template image all the same, and only the sign has its own colour. In
// its own dark grey it was not to be seen on a dark bar.
bool inOneColourButForASign(const QImage &image)
{
    int coloured = 0;
    std::vector<int> greys;
    const QImage straight = image.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < straight.height(); ++y) {
        const QRgb *row = reinterpret_cast<const QRgb *>(straight.constScanLine(y));
        for (int x = 0; x < straight.width(); ++x) {
            if (qAlpha(row[x]) < 200) {
                continue;
            }
            if (colourOf(row[x]) > 0) {
                ++coloured;
            } else {
                greys.push_back(qGray(row[x]));
            }
        }
    }
    if (greys.empty() || coloured * 2 > int(greys.size())) {
        return false;
    }
    // One grey: nearly all of it close to the middle one. A picture has many.
    std::nth_element(greys.begin(), greys.begin() + greys.size() / 2, greys.end());
    const int middle = greys[greys.size() / 2];
    const auto near = std::count_if(greys.cbegin(), greys.cend(), [middle](int grey) {
        return std::abs(grey - middle) <= 24;
    });
    return near * 10 >= qsizetype(greys.size()) * 9;
}
}

StatusNotifier::StatusNotifier(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    m_hostName = QStringLiteral("org.kde.StatusNotifierHost-%1").arg(QCoreApplication::applicationPid());
    bus.registerService(m_hostName);
    // The watcher is a part of KDE's service daemon, started on request; when the daemon
    // starts again the host says it is there again.
    bus.connect(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"), QStringLiteral("org.freedesktop.DBus"),
                QStringLiteral("NameOwnerChanged"), this, SLOT(watcherChanged(QString, QString, QString)));
    bus.connect(watcherService, watcherPath, watcherInterface, QStringLiteral("StatusNotifierItemRegistered"), this, SLOT(registered(QString)));
    bus.connect(watcherService, watcherPath, watcherInterface, QStringLiteral("StatusNotifierItemUnregistered"), this, SLOT(unregistered(QString)));
    QDBusMessage load = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kded6"), QStringLiteral("/kded"), QStringLiteral("org.kde.kded6"),
                                                       QStringLiteral("loadModule"));
    load << QStringLiteral("statusnotifierwatcher");
    auto *loading = new QDBusPendingCallWatcher(bus.asyncCall(load), this);
    connect(loading, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *call) {
        call->deleteLater();
        host();
    });
}

QVariantList StatusNotifier::items() const
{
    QVariantList list;
    for (const Item &item : m_items) {
        // A passive item says there is nothing to see now (the specification lets a host
        // leave it out, as Plasma's tray does into its hidden ones).
        if (item.status == QLatin1String("Passive")) {
            continue;
        }
        list.append(QVariantMap{
            {QStringLiteral("key"), item.key},
            {QStringLiteral("service"), item.service},
            {QStringLiteral("path"), item.path},
            {QStringLiteral("menuPath"), item.menuPath},
            {QStringLiteral("itemIsMenu"), item.itemIsMenu},
            {QStringLiteral("title"), item.title},
            {QStringLiteral("revision"), item.revision},
        });
    }
    return list;
}

// Tells the watcher there is a host, and takes the items it already has.
void StatusNotifier::host()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    QDBusMessage hello = QDBusMessage::createMethodCall(watcherService, watcherPath, watcherInterface, QStringLiteral("RegisterStatusNotifierHost"));
    hello << m_hostName;
    bus.asyncCall(hello);

    QDBusMessage list = QDBusMessage::createMethodCall(watcherService, watcherPath, properties, QStringLiteral("Get"));
    list << watcherInterface << QStringLiteral("RegisteredStatusNotifierItems");
    auto *call = new QDBusPendingCallWatcher(bus.asyncCall(list), this);
    connect(call, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *call) {
        call->deleteLater();
        QDBusPendingReply<QDBusVariant> reply = *call;
        if (reply.isError()) {
            return;
        }
        for (const QString &name : reply.value().variant().toStringList()) {
            registered(name);
        }
    });
}

void StatusNotifier::watcherChanged(const QString &name, const QString &, const QString &newOwner)
{
    if (name == watcherService && !newOwner.isEmpty()) {
        host();
        return;
    }
    // An app that ends without saying so: its items go with it.
    if (newOwner.isEmpty() && name.startsWith(QLatin1Char(':'))) {
        bool gone = false;
        for (int i = m_items.size() - 1; i >= 0; --i) {
            if (m_items.at(i).owner == name || m_items.at(i).service == name) {
                QMutexLocker lock(&m_picturesLock);
                m_pictures.remove(m_items.at(i).key);
                m_items.removeAt(i);
                gone = true;
            }
        }
        if (gone) {
            Q_EMIT itemsChanged();
        }
    }
}

void StatusNotifier::registered(const QString &name)
{
    for (const Item &item : std::as_const(m_items)) {
        if (item.name == name) {
            return;
        }
    }
    Item item;
    item.key = m_nextKey++;
    item.name = name;
    split(name, &item.service, &item.path);
    QDBusConnection bus = QDBusConnection::sessionBus();
    item.owner = item.service.startsWith(QLatin1Char(':')) ? item.service : bus.interface()->serviceOwner(item.service).value();
    m_items.append(item);
    // Every change an item tells of: its icon, its status, its title, its tooltip.
    for (const QString &signal : {QStringLiteral("NewIcon"), QStringLiteral("NewAttentionIcon"), QStringLiteral("NewOverlayIcon"),
                                  QStringLiteral("NewTitle"), QStringLiteral("NewToolTip"), QStringLiteral("NewStatus"), QStringLiteral("NewMenu")}) {
        bus.connect(item.service, item.path, kdeItem, signal, this, SLOT(itemChanged(QDBusMessage)));
        bus.connect(item.service, item.path, freedesktopItem, signal, this, SLOT(itemChanged(QDBusMessage)));
    }
    read(item.key);
}

void StatusNotifier::unregistered(const QString &name)
{
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items.at(i).name == name) {
            QMutexLocker lock(&m_picturesLock);
            m_pictures.remove(m_items.at(i).key);
            m_items.removeAt(i);
            lock.unlock();
            Q_EMIT itemsChanged();
            return;
        }
    }
}

void StatusNotifier::itemChanged(const QDBusMessage &message)
{
    for (const Item &item : std::as_const(m_items)) {
        if ((item.owner == message.service() || item.service == message.service()) && item.path == message.path()) {
            read(item.key);
        }
    }
}

StatusNotifier::Item *StatusNotifier::find(int key)
{
    for (Item &item : m_items) {
        if (item.key == key) {
            return &item;
        }
    }
    return nullptr;
}

void StatusNotifier::read(int key)
{
    const Item *item = find(key);
    if (item) {
        readWith(key, item->interface.isEmpty() ? kdeItem : item->interface);
    }
}

// All of an item's properties at once; an item that does not know KDE's name for the
// interface is asked by the freedesktop one.
void StatusNotifier::readWith(int key, const QString &interface)
{
    const Item *item = find(key);
    if (!item) {
        return;
    }
    QDBusMessage all = QDBusMessage::createMethodCall(item->service, item->path, properties, QStringLiteral("GetAll"));
    all << interface;
    auto *call = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(all), this);
    connect(call, &QDBusPendingCallWatcher::finished, this, [this, key, interface](QDBusPendingCallWatcher *call) {
        call->deleteLater();
        QDBusPendingReply<QVariantMap> reply = *call;
        Item *item = find(key);
        if (!item) {
            return;
        }
        if (reply.isError() || reply.value().isEmpty()) {
            if (interface == kdeItem && item->interface.isEmpty()) {
                readWith(key, freedesktopItem);
            }
            return;
        }
        item->interface = interface;
        take(key, reply.value());
    });
}

void StatusNotifier::take(int key, const QVariantMap &is)
{
    Item *item = find(key);
    if (!item) {
        return;
    }
    item->title = is.value(QStringLiteral("Title")).toString();
    item->status = is.value(QStringLiteral("Status")).toString();
    item->itemIsMenu = is.value(QStringLiteral("ItemIsMenu")).toBool();
    item->menuPath = is.value(QStringLiteral("Menu")).value<QDBusObjectPath>().path();
    if (item->menuPath == QLatin1String("/")) {
        item->menuPath.clear();
    }

    // The icon that asks for attention while the item does, where it has one.
    const QString themePath = is.value(QStringLiteral("IconThemePath")).toString();
    QImage picture;
    if (item->status == QLatin1String("NeedsAttention")) {
        picture = namedIcon(is.value(QStringLiteral("AttentionIconName")).toString(), themePath);
        if (picture.isNull()) {
            picture = largestPixmap(is.value(QStringLiteral("AttentionIconPixmap")));
        }
    }
    if (picture.isNull()) {
        picture = namedIcon(is.value(QStringLiteral("IconName")).toString(), themePath);
    }
    if (picture.isNull()) {
        picture = largestPixmap(is.value(QStringLiteral("IconPixmap")));
    }
    {
        QMutexLocker lock(&m_picturesLock);
        Picture &kept = m_pictures[key];
        kept.image = picture.convertToFormat(QImage::Format_ARGB32_Premultiplied);
        kept.oneColour = inOneColour(picture)
            || is.value(QStringLiteral("IconName")).toString().endsWith(QLatin1String("-symbolic"));
        kept.signedOne = !kept.oneColour && inOneColourButForASign(picture);
    }
    item->revision++;
    Q_EMIT itemsChanged();
}

void StatusNotifier::call(int key, const QString &method, const QVariantList &arguments)
{
    const Item *item = find(key);
    if (!item) {
        return;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(item->service, item->path, item->interface.isEmpty() ? kdeItem : item->interface, method);
    message.setArguments(arguments);
    QDBusConnection::sessionBus().asyncCall(message);
}

void StatusNotifier::activate(int key, int x, int y)
{
    call(key, QStringLiteral("Activate"), {x, y});
}

void StatusNotifier::secondaryActivate(int key, int x, int y)
{
    call(key, QStringLiteral("SecondaryActivate"), {x, y});
}

void StatusNotifier::contextMenu(int key, int x, int y)
{
    call(key, QStringLiteral("ContextMenu"), {x, y});
}

void StatusNotifier::scroll(int key, int delta, bool horizontal)
{
    call(key, QStringLiteral("Scroll"), {delta, horizontal ? QStringLiteral("horizontal") : QStringLiteral("vertical")});
}

QImage StatusNotifier::icon(int key, int size, const QColor &ink)
{
    Picture picture;
    {
        QMutexLocker lock(&m_picturesLock);
        picture = m_pictures.value(key);
    }
    if (picture.image.isNull()) {
        return {};
    }
    QImage shown = picture.image.scaled(size, size, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (picture.oneColour) {
        // Only its shape is kept, filled with the bar's colour.
        QPainter painter(&shown);
        painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
        painter.fillRect(shown.rect(), ink);
    } else if (picture.signedOne) {
        shown = shown.convertToFormat(QImage::Format_ARGB32);
        for (int y = 0; y < shown.height(); ++y) {
            QRgb *row = reinterpret_cast<QRgb *>(shown.scanLine(y));
            for (int x = 0; x < shown.width(); ++x) {
                const qreal own = colourOf(row[x]);
                const auto mixed = [own](int sign, int bar) {
                    return qRound(sign * own + bar * (1 - own));
                };
                row[x] = qRgba(mixed(qRed(row[x]), ink.red()), mixed(qGreen(row[x]), ink.green()), mixed(qBlue(row[x]), ink.blue()), qAlpha(row[x]));
            }
        }
    }
    return shown;
}

StatusNotifierIcons::StatusNotifierIcons(StatusNotifier *notifier)
    : QQuickImageProvider(QQuickImageProvider::Image)
    , m_notifier(notifier)
{
}

QImage StatusNotifierIcons::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QStringList parts = id.split(QLatin1Char('/'));
    const int key = parts.value(0).toInt();
    const QColor ink(QLatin1Char('#') + parts.value(1));
    const int side = requestedSize.isValid() ? std::max(requestedSize.width(), requestedSize.height()) : 36;
    QImage image = m_notifier->icon(key, side, ink.isValid() ? ink : QColor(Qt::white));
    if (size) {
        *size = image.size();
    }
    return image;
}

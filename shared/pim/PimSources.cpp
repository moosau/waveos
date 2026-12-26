#include "PimSources.h"
#include "Eds.h"

#include <QUrl>
#include <QUuid>

namespace
{
QString stringProperty(gpointer object, const char *name)
{
    gchar *value = nullptr;
    g_object_get(object, name, &value, nullptr);
    return Eds::fromUtf8Free(value);
}

bool boolProperty(gpointer object, const char *name)
{
    gboolean value = FALSE;
    g_object_get(object, name, &value, nullptr);
    return value;
}

QString displayName(ESource *source)
{
    return Eds::fromUtf8Free(Eds::api().e_source_dup_display_name(source));
}

// A new source's uid, as EDS makes them (a long hex string, unique).
QByteArray newUid()
{
    return QUuid::createUuid().toString(QUuid::Id128).toUtf8();
}

void registryChanged(ESourceRegistry *, ESource *, gpointer self)
{
    static_cast<QTimer *>(self)->start();
}

// What a group is called and of what kind, from a source's parent.
struct Group {
    QString uid;
    QString name;
    QString kind;
    int order;
};

Group groupOf(ESource *source)
{
    const Eds::Api &eds = Eds::api();
    const QString parent = QString::fromUtf8(eds.e_source_get_parent(source));
    if (parent.isEmpty() || parent == QLatin1String("local-stub")) {
        return {QStringLiteral("local-stub"), QStringLiteral("On My Computer"), QStringLiteral("local"), 1};
    }
    if (parent == QLatin1String("webcal-stub")) {
        return {parent, QStringLiteral("Subscriptions"), QStringLiteral("subscription"), 2};
    }
    if (parent.endsWith(QLatin1String("-stub"))) {
        return {QStringLiteral("other"), QStringLiteral("Other"), QStringLiteral("other"), 3};
    }
    QString name = parent;
    if (ESource *account = eds.e_source_registry_ref_source(Eds::registry(), parent.toUtf8().constData())) {
        name = displayName(account);
        g_object_unref(account);
    }
    return {parent, name, QStringLiteral("remote"), 0};
}
}

PimSources::PimSources(QObject *parent)
    : QObject(parent)
{
    // Many changes come together (an account brings all its calendars): one reload.
    m_later.setSingleShot(true);
    m_later.setInterval(80);
    connect(&m_later, &QTimer::timeout, this, &PimSources::reload);
    if (ESourceRegistry *registry = Eds::registry()) {
        for (const char *signal : {"source-added", "source-removed", "source-changed", "source-enabled", "source-disabled"}) {
            g_signal_connect(registry, signal, G_CALLBACK(registryChanged), &m_later);
        }
    }
    reload();
}

PimSources::~PimSources()
{
    if (ESourceRegistry *registry = Eds::registry()) {
        g_signal_handlers_disconnect_by_data(registry, &m_later);
    }
}

void PimSources::setKind(const QString &kind)
{
    if (kind == m_kind) {
        return;
    }
    m_kind = kind;
    Q_EMIT kindChanged();
    reload();
}

QString PimSources::extension() const
{
    if (m_kind == QLatin1String("tasks")) {
        return QStringLiteral("Task List");
    }
    if (m_kind == QLatin1String("contacts")) {
        return QStringLiteral("Address Book");
    }
    return QStringLiteral("Calendar");
}

QStringList PimSources::palette() const
{
    // WaveOS's system colours (Light): red, orange, yellow, green, blue, purple, brown.
    return {QStringLiteral("#ff3b30"), QStringLiteral("#ff9500"), QStringLiteral("#ffcc00"), QStringLiteral("#34c759"),
            QStringLiteral("#007aff"), QStringLiteral("#af52de"), QStringLiteral("#a2845e")};
}

void PimSources::reload()
{
    ESourceRegistry *registry = Eds::registry();
    m_available = registry != nullptr;
    m_error = registry ? QString() : Eds::error();
    m_sources.clear();
    m_accounts.clear();
    m_default.clear();
    if (!registry) {
        Q_EMIT changed();
        return;
    }
    const Eds::Api &eds = Eds::api();
    const QByteArray ext = extension().toUtf8();
    const bool contacts = m_kind == QLatin1String("contacts");

    struct Entry {
        Group group;
        QVariantMap map;
    };
    QList<Entry> entries;
    GList *all = eds.e_source_registry_list_sources(registry, ext.constData());
    for (GList *each = all; each; each = each->next) {
        ESource *source = static_cast<ESource *>(each->data);
        if (!eds.e_source_get_enabled(source)) {
            continue;
        }
        gpointer extension = eds.e_source_get_extension(source, ext.constData());
        const QString backend = stringProperty(extension, "backend-name");
        // The weather calendar needs a place set in Evolution; it is left out.
        if (backend == QLatin1String("weather")) {
            continue;
        }
        const Group group = groupOf(source);
        QVariantMap map;
        map[QStringLiteral("uid")] = QString::fromUtf8(eds.e_source_get_uid(source));
        map[QStringLiteral("name")] = displayName(source);
        map[QStringLiteral("color")] = contacts ? QString() : stringProperty(extension, "color");
        map[QStringLiteral("selected")] = contacts ? true : boolProperty(extension, "selected");
        map[QStringLiteral("account")] = group.name;
        map[QStringLiteral("accountUid")] = group.uid;
        map[QStringLiteral("accountKind")] = group.kind;
        map[QStringLiteral("backend")] = backend;
        map[QStringLiteral("readOnly")] = backend == QLatin1String("contacts") || backend == QLatin1String("webcal")
                                       || backend == QLatin1String("weather");
        map[QStringLiteral("removable")] = bool(eds.e_source_get_removable(source) || eds.e_source_get_remote_deletable(source));
        entries.append({group, map});
    }
    g_list_free_full(all, g_object_unref);

    std::stable_sort(entries.begin(), entries.end(), [](const Entry &a, const Entry &b) {
        if (a.group.order != b.group.order) {
            return a.group.order < b.group.order;
        }
        if (a.group.name != b.group.name) {
            return a.group.name.localeAwareCompare(b.group.name) < 0;
        }
        return a.map.value(QStringLiteral("name")).toString().localeAwareCompare(b.map.value(QStringLiteral("name")).toString()) < 0;
    });
    QString lastGroup;
    for (const Entry &entry : entries) {
        m_sources.append(entry.map);
        if (entry.group.uid != lastGroup) {
            lastGroup = entry.group.uid;
            m_accounts.append(QVariantMap{{QStringLiteral("uid"), entry.group.uid},
                                          {QStringLiteral("name"), entry.group.name},
                                          {QStringLiteral("kind"), entry.group.kind}});
        }
    }
    // Accounts with nothing of this kind in them yet are listed too, so that something can be
    // made in them.
    GList *collections = eds.e_source_registry_list_sources(registry, "Collection");
    for (GList *each = collections; each; each = each->next) {
        ESource *source = static_cast<ESource *>(each->data);
        const QString uid = QString::fromUtf8(eds.e_source_get_uid(source));
        bool listed = false;
        for (const QVariant &account : std::as_const(m_accounts)) {
            listed = listed || account.toMap().value(QStringLiteral("uid")).toString() == uid;
        }
        if (!listed && eds.e_source_get_enabled(source)) {
            m_accounts.prepend(QVariantMap{{QStringLiteral("uid"), uid},
                                           {QStringLiteral("name"), displayName(source)},
                                           {QStringLiteral("kind"), QStringLiteral("remote")}});
        }
    }
    g_list_free_full(collections, g_object_unref);

    const QString system = m_kind == QLatin1String("tasks") ? QStringLiteral("system-task-list")
                         : contacts ? QStringLiteral("system-address-book") : QStringLiteral("system-calendar");
    for (const QVariant &each : std::as_const(m_sources)) {
        const QVariantMap map = each.toMap();
        if (map.value(QStringLiteral("readOnly")).toBool()) {
            continue;
        }
        if (m_default.isEmpty() || map.value(QStringLiteral("uid")).toString() == system) {
            m_default = map.value(QStringLiteral("uid")).toString();
        }
    }
    Q_EMIT changed();
}

QVariantMap PimSources::source(const QString &uid) const
{
    for (const QVariant &each : m_sources) {
        if (each.toMap().value(QStringLiteral("uid")).toString() == uid) {
            return each.toMap();
        }
    }
    return {};
}

QString PimSources::create(const QString &name, const QString &color, const QString &accountUid)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return QString();
    }
    const Eds::Api &eds = Eds::api();
    GError *failure = nullptr;
    ESource *source = eds.e_source_new_with_uid(newUid().constData(), nullptr, &failure);
    if (!source) {
        m_error = Eds::take(failure);
        Q_EMIT changed();
        return QString();
    }
    const bool remote = !accountUid.isEmpty() && accountUid != QLatin1String("local-stub");
    eds.e_source_set_display_name(source, name.toUtf8().constData());
    eds.e_source_set_parent(source, remote ? accountUid.toUtf8().constData() : "local-stub");
    const QByteArray ext = extension().toUtf8();
    gpointer extension = eds.e_source_get_extension(source, ext.constData());
    const bool contacts = m_kind == QLatin1String("contacts");
    g_object_set(extension, "backend-name", remote ? (contacts ? "carddav" : "caldav") : "local", nullptr);
    if (!contacts && !color.isEmpty()) {
        g_object_set(extension, "color", color.toUtf8().constData(), nullptr);
    }
    if (contacts) {
        // Its people's birthdays in Calendar's Birthdays, as every address book's are.
        g_object_set(eds.e_source_get_extension(source, "Contacts Backend"), "include-me", TRUE, nullptr);
    }
    bool done = false;
    if (remote) {
        // Made on the server (MKCALENDAR or MKCOL), which the account then lists.
        if (ESource *account = eds.e_source_registry_ref_source(registry, accountUid.toUtf8().constData())) {
            done = eds.e_source_remote_create_sync(account, source, nullptr, &failure);
            g_object_unref(account);
        }
    } else {
        GList *list = g_list_append(nullptr, source);
        done = eds.e_source_registry_create_sources_sync(registry, list, nullptr, &failure);
        g_list_free(list);
    }
    const QString uid = QString::fromUtf8(eds.e_source_get_uid(source));
    g_object_unref(source);
    if (!done) {
        m_error = Eds::take(failure);
        if (m_error.isEmpty()) {
            m_error = QStringLiteral("The account could not make it.");
        }
        Q_EMIT changed();
        return QString();
    }
    reload();
    return uid;
}

namespace
{
template<typename Change>
bool commit(const QString &uid, const QString &extension, Change change)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return false;
    }
    const Eds::Api &eds = Eds::api();
    ESource *source = eds.e_source_registry_ref_source(registry, uid.toUtf8().constData());
    if (!source) {
        return false;
    }
    change(source, eds.e_source_get_extension(source, extension.toUtf8().constData()));
    GError *failure = nullptr;
    const bool done = eds.e_source_registry_commit_source_sync(registry, source, nullptr, &failure);
    g_clear_error(&failure);
    g_object_unref(source);
    return done;
}
}

bool PimSources::rename(const QString &uid, const QString &name)
{
    return !name.trimmed().isEmpty() && commit(uid, extension(), [&](ESource *source, gpointer) {
        Eds::api().e_source_set_display_name(source, name.trimmed().toUtf8().constData());
    });
}

bool PimSources::setColor(const QString &uid, const QString &color)
{
    return commit(uid, extension(), [&](ESource *, gpointer extension) {
        g_object_set(extension, "color", color.toUtf8().constData(), nullptr);
    });
}

bool PimSources::setSelected(const QString &uid, bool selected)
{
    if (m_kind == QLatin1String("contacts")) {
        return false;
    }
    // Shown at once; the registry's own word follows.
    for (QVariant &each : m_sources) {
        QVariantMap map = each.toMap();
        if (map.value(QStringLiteral("uid")).toString() == uid) {
            map[QStringLiteral("selected")] = selected;
            each = map;
        }
    }
    Q_EMIT changed();
    return commit(uid, extension(), [&](ESource *, gpointer extension) {
        g_object_set(extension, "selected", gboolean(selected), nullptr);
    });
}

bool PimSources::remove(const QString &uid)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return false;
    }
    const Eds::Api &eds = Eds::api();
    ESource *source = eds.e_source_registry_ref_source(registry, uid.toUtf8().constData());
    if (!source) {
        return false;
    }
    GError *failure = nullptr;
    bool done = false;
    if (eds.e_source_get_remote_deletable(source)) {
        done = eds.e_source_remote_delete_sync(source, nullptr, &failure);
    } else if (eds.e_source_get_removable(source)) {
        done = eds.e_source_remove_sync(source, nullptr, &failure);
    }
    m_error = Eds::take(failure);
    g_object_unref(source);
    reload();
    return done;
}

QString PimSources::addAccount(const QString &name, const QString &address, const QString &user, const QString &password)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return Eds::error();
    }
    QString text = address.trimmed();
    if (!text.contains(QLatin1String("://"))) {
        text = QStringLiteral("https://") + text;
    }
    const QUrl url(text);
    if (!url.isValid() || url.host().isEmpty()) {
        return QStringLiteral("The server address isn't valid.");
    }
    const bool secure = url.scheme() == QLatin1String("https");
    const Eds::Api &eds = Eds::api();
    GError *failure = nullptr;
    ESource *source = eds.e_source_new_with_uid(newUid().constData(), nullptr, &failure);
    if (!source) {
        return Eds::take(failure);
    }
    const QString title = name.trimmed().isEmpty() ? url.host() : name.trimmed();
    eds.e_source_set_display_name(source, title.toUtf8().constData());
    // A collection of EDS's "webdav" kind: it finds the account's calendars, reminder
    // lists and address books on the server (its principal's homes) and keeps them listed.
    gpointer collection = eds.e_source_get_extension(source, "Collection");
    const QByteArray link = url.toString().toUtf8();
    g_object_set(collection, "backend-name", "webdav", "identity", user.toUtf8().constData(), "calendar-url", link.constData(),
                 "contacts-url", link.constData(), "calendar-enabled", TRUE, "contacts-enabled", TRUE, "mail-enabled", FALSE,
                 nullptr);
    gpointer authentication = eds.e_source_get_extension(source, "Authentication");
    g_object_set(authentication, "host", url.host().toUtf8().constData(), "port", guint(url.port(secure ? 443 : 80)), "user",
                 user.toUtf8().constData(), "method", "plain/password", "remember-password", TRUE, nullptr);
    gpointer security = eds.e_source_get_extension(source, "Security");
    g_object_set(security, "method", secure ? "tls" : "none", nullptr);
    GList *list = g_list_append(nullptr, source);
    const bool made = eds.e_source_registry_create_sources_sync(registry, list, nullptr, &failure);
    g_list_free(list);
    if (made) {
        eds.e_source_store_password_sync(source, password.toUtf8().constData(), TRUE, nullptr, &failure);
        g_clear_error(&failure);
        eds.e_source_registry_refresh_backend_sync(registry, eds.e_source_get_uid(source), nullptr, &failure);
        g_clear_error(&failure);
    }
    const QString message = made ? QString() : Eds::take(failure);
    g_object_unref(source);
    reload();
    return message;
}

bool PimSources::removeAccount(const QString &uid)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return false;
    }
    const Eds::Api &eds = Eds::api();
    ESource *source = eds.e_source_registry_ref_source(registry, uid.toUtf8().constData());
    if (!source) {
        return false;
    }
    GError *failure = nullptr;
    const bool done = eds.e_source_remove_sync(source, nullptr, &failure);
    g_clear_error(&failure);
    g_object_unref(source);
    reload();
    return done;
}

QString PimSources::subscribe(const QString &address, const QString &name, const QString &color)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return QString();
    }
    QString text = address.trimmed();
    if (text.startsWith(QLatin1String("webcal://"))) {
        text = QStringLiteral("https://") + text.mid(9);
    } else if (!text.contains(QLatin1String("://"))) {
        text = QStringLiteral("https://") + text;
    }
    GUri *uri = g_uri_parse(text.toUtf8().constData(), G_URI_FLAGS_PARSE_RELAXED, nullptr);
    if (!uri) {
        m_error = QStringLiteral("The calendar's address isn't valid.");
        Q_EMIT changed();
        return QString();
    }
    const Eds::Api &eds = Eds::api();
    GError *failure = nullptr;
    ESource *source = eds.e_source_new_with_uid(newUid().constData(), nullptr, &failure);
    if (!source) {
        g_uri_unref(uri);
        m_error = Eds::take(failure);
        Q_EMIT changed();
        return QString();
    }
    const QString title = name.trimmed().isEmpty() ? QUrl(text).host() : name.trimmed();
    eds.e_source_set_display_name(source, title.toUtf8().constData());
    eds.e_source_set_parent(source, "webcal-stub");
    gpointer calendar = eds.e_source_get_extension(source, "Calendar");
    g_object_set(calendar, "backend-name", "webcal", "color", color.toUtf8().constData(), nullptr);
    gpointer webdav = eds.e_source_get_extension(source, "WebDAV Backend");
    g_object_set(webdav, "uri", uri, nullptr);
    g_uri_unref(uri);
    // Read again every 30 minutes, as long as it is subscribed to.
    gpointer refresh = eds.e_source_get_extension(source, "Refresh");
    g_object_set(refresh, "enabled", TRUE, "interval-minutes", guint(30), nullptr);
    GList *list = g_list_append(nullptr, source);
    const bool made = eds.e_source_registry_create_sources_sync(registry, list, nullptr, &failure);
    g_list_free(list);
    const QString uid = made ? QString::fromUtf8(eds.e_source_get_uid(source)) : QString();
    m_error = Eds::take(failure);
    g_object_unref(source);
    reload();
    return uid;
}

void PimSources::refresh(const QString &uid)
{
    ESourceRegistry *registry = Eds::registry();
    if (!registry) {
        return;
    }
    GError *failure = nullptr;
    for (const QVariant &each : std::as_const(m_accounts)) {
        const QVariantMap account = each.toMap();
        if (account.value(QStringLiteral("kind")).toString() != QLatin1String("remote")) {
            continue;
        }
        const QString accountUid = account.value(QStringLiteral("uid")).toString();
        if (uid.isEmpty() || uid == accountUid) {
            Eds::api().e_source_registry_refresh_backend_sync(registry, accountUid.toUtf8().constData(), nullptr, &failure);
            g_clear_error(&failure);
        }
    }
}

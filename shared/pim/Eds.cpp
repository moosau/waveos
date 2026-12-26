#include "Eds.h"

#include <QFile>
#include <QTimeZone>

#include <dlfcn.h>

namespace Eds
{
namespace
{
Api theApi;
bool tried = false;
bool loaded = false;
QString loadError;
ESourceRegistry *theRegistry = nullptr;
bool registryTried = false;
ICalTimezone *theZone = nullptr;

struct Library {
    const char *file;
    void *handle = nullptr;
};

// The libraries by their run-time names (the packages' sonames on Ubuntu 26.04).
Library libraries[] = {
    {"libedataserver-1.2.so.27"},
    {"libecal-2.0.so.3"},
    {"libebook-1.2.so.21"},
    {"libebook-contacts-1.2.so.4"},
    {"libical-glib.so.3"},
};

template<typename F>
bool resolve(F &slot, const char *name)
{
    for (Library &library : libraries) {
        if (library.handle) {
            if (void *found = dlsym(library.handle, name)) {
                slot = reinterpret_cast<F>(found);
                return true;
            }
        }
    }
    loadError = QStringLiteral("Evolution Data Server has no %1.").arg(QString::fromLatin1(name));
    return false;
}

gpointer credentials = nullptr;

// A calendar or address book on a server asks for its password (its account's, kept in the
// keyring when the account was added): it is looked up and handed over, as Evolution's
// prompter does without asking when the keyring has it. A password the server refused is
// left for the app to ask again (the account's sheet).
void credentialsRequired(ESource *source, int reason, const gchar *, guint, const GError *, gpointer)
{
    // E_SOURCE_CREDENTIALS_REASON_REQUIRED
    if (reason != 1 || !credentials) {
        return;
    }
    gpointer found = nullptr;
    GError *failure = nullptr;
    if (theApi.e_source_credentials_provider_lookup_sync(credentials, source, nullptr, &found, &failure) && found) {
        theApi.e_source_invoke_authenticate_sync(source, found, nullptr, &failure);
        theApi.e_named_parameters_free(found);
    }
    g_clear_error(&failure);
}

void watchCredentials(ESource *source)
{
    if (!g_object_get_data(G_OBJECT(source), "waveos-credentials")) {
        g_object_set_data(G_OBJECT(source), "waveos-credentials", GINT_TO_POINTER(1));
        g_signal_connect(source, "credentials-required", G_CALLBACK(credentialsRequired), nullptr);
    }
}

void sourceAdded(ESourceRegistry *, ESource *source, gpointer)
{
    watchCredentials(source);
}
}

bool load()
{
    if (tried) {
        return loaded;
    }
    tried = true;
    for (Library &library : libraries) {
        library.handle = dlopen(library.file, RTLD_NOW | RTLD_GLOBAL);
        if (!library.handle) {
            loadError = QStringLiteral("%1 is not installed.").arg(QString::fromLatin1(library.file));
            return false;
        }
    }
#define RESOLVE(name)                                                                                                  \
    if (!resolve(theApi.name, #name)) {                                                                                \
        return false;                                                                                                  \
    }
    RESOLVE(e_source_registry_new_sync)
    RESOLVE(e_source_registry_list_sources)
    RESOLVE(e_source_registry_ref_source)
    RESOLVE(e_source_registry_create_sources_sync)
    RESOLVE(e_source_registry_commit_source_sync)
    RESOLVE(e_source_registry_refresh_backend_sync)
    RESOLVE(e_source_new_with_uid)
    RESOLVE(e_source_remove_sync)
    RESOLVE(e_source_remote_create_sync)
    RESOLVE(e_source_remote_delete_sync)
    RESOLVE(e_source_store_password_sync)
    RESOLVE(e_source_get_extension)
    RESOLVE(e_source_has_extension)
    RESOLVE(e_source_get_uid)
    RESOLVE(e_source_get_parent)
    RESOLVE(e_source_set_parent)
    RESOLVE(e_source_dup_display_name)
    RESOLVE(e_source_set_display_name)
    RESOLVE(e_source_get_writable)
    RESOLVE(e_source_get_removable)
    RESOLVE(e_source_get_remote_deletable)
    RESOLVE(e_source_get_enabled)
    RESOLVE(e_client_is_readonly)
    RESOLVE(e_client_refresh_sync)
    RESOLVE(e_source_credentials_provider_new)
    RESOLVE(e_source_credentials_provider_lookup_sync)
    RESOLVE(e_source_invoke_authenticate_sync)
    RESOLVE(e_named_parameters_free)
    RESOLVE(e_cal_client_connect_sync)
    RESOLVE(e_cal_client_get_object_list_sync)
    RESOLVE(e_cal_client_generate_instances_for_object_sync)
    RESOLVE(e_cal_client_create_object_sync)
    RESOLVE(e_cal_client_modify_object_sync)
    RESOLVE(e_cal_client_remove_object_sync)
    RESOLVE(e_cal_client_add_timezone_sync)
    RESOLVE(e_cal_client_set_default_timezone)
    RESOLVE(e_cal_client_get_view_sync)
    RESOLVE(e_cal_client_view_start)
    RESOLVE(e_reminder_watcher_new)
    RESOLVE(e_reminder_watcher_set_default_zone)
    RESOLVE(e_reminder_watcher_snooze)
    RESOLVE(e_reminder_watcher_dismiss_sync)
    RESOLVE(e_reminder_data_get_source_uid)
    RESOLVE(e_reminder_data_get_component)
    RESOLVE(e_reminder_data_get_instance)
    RESOLVE(e_reminder_data_copy)
    RESOLVE(e_reminder_data_free)
    RESOLVE(e_cal_component_get_icalcomponent)
    RESOLVE(e_cal_component_alarm_instance_get_occur_start)
    RESOLVE(e_cal_component_alarm_instance_get_time)
    RESOLVE(e_book_client_connect_sync)
    RESOLVE(e_book_client_get_contacts_sync)
    RESOLVE(e_book_client_add_contact_sync)
    RESOLVE(e_book_client_modify_contact_sync)
    RESOLVE(e_book_client_remove_contact_by_uid_sync)
    RESOLVE(e_book_client_get_view_sync)
    RESOLVE(e_book_client_view_start)
    RESOLVE(e_contact_new_from_vcard)
    RESOLVE(e_vcard_to_string)
    RESOLVE(i_cal_component_new_from_string)
    RESOLVE(i_cal_component_as_ical_string)
    RESOLVE(i_cal_component_get_uid)
    RESOLVE(i_cal_component_get_recurrenceid)
    RESOLVE(i_cal_timezone_get_builtin_timezone)
    RESOLVE(i_cal_timezone_get_utc_timezone)
    RESOLVE(i_cal_timezone_get_tzid)
    RESOLVE(i_cal_time_as_timet_with_zone)
    RESOLVE(i_cal_time_is_date)
    RESOLVE(i_cal_time_is_utc)
    RESOLVE(i_cal_time_get_timezone)
    RESOLVE(i_cal_time_get_year)
    RESOLVE(i_cal_time_get_month)
    RESOLVE(i_cal_time_get_day)
#undef RESOLVE
    loaded = true;
    return true;
}

const Api &api()
{
    return theApi;
}

QString error()
{
    return loadError;
}

ESourceRegistry *registry()
{
    if (registryTried || !load()) {
        return theRegistry;
    }
    registryTried = true;
    GError *failure = nullptr;
    theRegistry = theApi.e_source_registry_new_sync(nullptr, &failure);
    if (!theRegistry) {
        loadError = take(failure);
        return nullptr;
    }
    credentials = theApi.e_source_credentials_provider_new(theRegistry);
    GList *all = theApi.e_source_registry_list_sources(theRegistry, nullptr);
    for (GList *each = all; each; each = each->next) {
        watchCredentials(static_cast<ESource *>(each->data));
    }
    g_list_free_full(all, g_object_unref);
    g_signal_connect(theRegistry, "source-added", G_CALLBACK(sourceAdded), nullptr);
    return theRegistry;
}

QString take(GError *&error)
{
    if (!error) {
        return QString();
    }
    const QString message = QString::fromUtf8(error->message);
    g_clear_error(&error);
    return message;
}

QString fromUtf8Free(gchar *text)
{
    const QString value = QString::fromUtf8(text);
    g_free(text);
    return value;
}

ICalTimezone *localZone()
{
    if (theZone || !load()) {
        return theZone;
    }
    // The zone's name, as the system keeps it (Europe/London); libical has every zone of
    // the tz database built in under it.
    QByteArray id = QTimeZone::systemTimeZoneId();
    if (id.isEmpty() || id == "UTC") {
        QFile file(QStringLiteral("/etc/timezone"));
        if (file.open(QIODevice::ReadOnly)) {
            id = file.readAll().trimmed();
        }
    }
    theZone = id.isEmpty() ? nullptr : theApi.i_cal_timezone_get_builtin_timezone(id.constData());
    if (!theZone) {
        theZone = theApi.i_cal_timezone_get_utc_timezone();
    }
    return theZone;
}

QString localZoneId()
{
    ICalTimezone *zone = localZone();
    return zone ? QString::fromUtf8(theApi.i_cal_timezone_get_tzid(zone)) : QStringLiteral("UTC");
}
}

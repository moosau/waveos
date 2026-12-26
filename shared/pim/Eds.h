#pragma once

#include <QString>

#include <ctime>
#include <gio/gio.h>

// Evolution Data Server, the store WaveOS's Calendar, Contacts and Reminders keep their
// calendars, address books and lists in. Its libraries are on every Ubuntu desktop (the
// registry, calendar and address book services run in the session), but not the files to
// build against them, so they are loaded when first needed and called through the
// prototypes written here, as Preview calls libqpdf. GLib's own headers are there, and its
// types are used as they are; EDS's and libical's objects are opaque pointers.

using ESourceRegistry = struct _ESourceRegistry;
using ESource = struct _ESource;
using EClient = struct _EClient;
using ECalClient = struct _ECalClient;
using ECalClientView = struct _ECalClientView;
using EBookClient = struct _EBookClient;
using EBookClientView = struct _EBookClientView;
using EContact = struct _EContact;
using EVCard = struct _EVCard;
using ICalComponent = struct _ICalComponent;
using ICalTime = struct _ICalTime;
using ICalTimezone = struct _ICalTimezone;
using EReminderWatcher = struct _EReminderWatcher;
using EReminderData = struct _EReminderData;
using ECalComponent = struct _ECalComponent;
using ECalComponentAlarmInstance = struct _ECalComponentAlarmInstance;

namespace Eds
{
// ECalClientSourceType.
enum CalendarKind { Events = 0, Tasks = 1, Memos = 2 };
// ECalObjModType: which occurrences of a repeating event a change is for.
enum Scope { This = 1 << 0, ThisAndPrior = 1 << 1, ThisAndFuture = 1 << 2, All = 0x07, OnlyThis = 1 << 3 };

using ECalRecurInstanceCb = gboolean (*)(ICalComponent *comp, ICalTime *start, ICalTime *end, gpointer data,
                                         GCancellable *cancellable, GError **error);

struct Api {
    // libedataserver
    ESourceRegistry *(*e_source_registry_new_sync)(GCancellable *, GError **);
    GList *(*e_source_registry_list_sources)(ESourceRegistry *, const gchar *extension);
    ESource *(*e_source_registry_ref_source)(ESourceRegistry *, const gchar *uid);
    gboolean (*e_source_registry_create_sources_sync)(ESourceRegistry *, GList *, GCancellable *, GError **);
    gboolean (*e_source_registry_commit_source_sync)(ESourceRegistry *, ESource *, GCancellable *, GError **);
    gboolean (*e_source_registry_refresh_backend_sync)(ESourceRegistry *, const gchar *uid, GCancellable *, GError **);
    ESource *(*e_source_new_with_uid)(const gchar *uid, GMainContext *, GError **);
    gboolean (*e_source_remove_sync)(ESource *, GCancellable *, GError **);
    gboolean (*e_source_remote_create_sync)(ESource *collection, ESource *scratch, GCancellable *, GError **);
    gboolean (*e_source_remote_delete_sync)(ESource *, GCancellable *, GError **);
    gboolean (*e_source_store_password_sync)(ESource *, const gchar *password, gboolean permanently, GCancellable *, GError **);
    gpointer (*e_source_get_extension)(ESource *, const gchar *name);
    gboolean (*e_source_has_extension)(ESource *, const gchar *name);
    const gchar *(*e_source_get_uid)(ESource *);
    const gchar *(*e_source_get_parent)(ESource *);
    void (*e_source_set_parent)(ESource *, const gchar *);
    gchar *(*e_source_dup_display_name)(ESource *);
    void (*e_source_set_display_name)(ESource *, const gchar *);
    gboolean (*e_source_get_writable)(ESource *);
    gboolean (*e_source_get_removable)(ESource *);
    gboolean (*e_source_get_remote_deletable)(ESource *);
    gboolean (*e_source_get_enabled)(ESource *);
    gboolean (*e_client_is_readonly)(EClient *);
    gboolean (*e_client_refresh_sync)(EClient *, GCancellable *, GError **);
    gpointer (*e_source_credentials_provider_new)(ESourceRegistry *);
    gboolean (*e_source_credentials_provider_lookup_sync)(gpointer provider, ESource *, GCancellable *,
                                                          gpointer *out_credentials, GError **);
    gboolean (*e_source_invoke_authenticate_sync)(ESource *, gpointer credentials, GCancellable *, GError **);
    void (*e_named_parameters_free)(gpointer);

    // libecal
    EClient *(*e_cal_client_connect_sync)(ESource *, int kind, guint32 wait, GCancellable *, GError **);
    gboolean (*e_cal_client_get_object_list_sync)(ECalClient *, const gchar *sexp, GSList **out, GCancellable *, GError **);
    void (*e_cal_client_generate_instances_for_object_sync)(ECalClient *, ICalComponent *, time_t start, time_t end,
                                                            GCancellable *, ECalRecurInstanceCb, gpointer);
    gboolean (*e_cal_client_create_object_sync)(ECalClient *, ICalComponent *, guint32 flags, gchar **out_uid,
                                                GCancellable *, GError **);
    gboolean (*e_cal_client_modify_object_sync)(ECalClient *, ICalComponent *, guint32 mod, guint32 flags,
                                                GCancellable *, GError **);
    gboolean (*e_cal_client_remove_object_sync)(ECalClient *, const gchar *uid, const gchar *rid, guint32 mod,
                                                guint32 flags, GCancellable *, GError **);
    gboolean (*e_cal_client_add_timezone_sync)(ECalClient *, ICalTimezone *, GCancellable *, GError **);
    void (*e_cal_client_set_default_timezone)(ECalClient *, ICalTimezone *);
    gboolean (*e_cal_client_get_view_sync)(ECalClient *, const gchar *sexp, ECalClientView **out, GCancellable *, GError **);
    void (*e_cal_client_view_start)(ECalClientView *, GError **);
    EReminderWatcher *(*e_reminder_watcher_new)(ESourceRegistry *);
    void (*e_reminder_watcher_set_default_zone)(EReminderWatcher *, ICalTimezone *);
    void (*e_reminder_watcher_snooze)(EReminderWatcher *, const EReminderData *, gint64 until);
    gboolean (*e_reminder_watcher_dismiss_sync)(EReminderWatcher *, const EReminderData *, GCancellable *, GError **);
    const gchar *(*e_reminder_data_get_source_uid)(const EReminderData *);
    ECalComponent *(*e_reminder_data_get_component)(const EReminderData *);
    const ECalComponentAlarmInstance *(*e_reminder_data_get_instance)(const EReminderData *);
    EReminderData *(*e_reminder_data_copy)(const EReminderData *);
    void (*e_reminder_data_free)(gpointer);
    ICalComponent *(*e_cal_component_get_icalcomponent)(ECalComponent *);
    time_t (*e_cal_component_alarm_instance_get_occur_start)(const ECalComponentAlarmInstance *);
    time_t (*e_cal_component_alarm_instance_get_time)(const ECalComponentAlarmInstance *);

    // libebook, libebook-contacts
    EClient *(*e_book_client_connect_sync)(ESource *, guint32 wait, GCancellable *, GError **);
    gboolean (*e_book_client_get_contacts_sync)(EBookClient *, const gchar *sexp, GSList **out, GCancellable *, GError **);
    gboolean (*e_book_client_add_contact_sync)(EBookClient *, EContact *, guint32 flags, gchar **out_uid,
                                               GCancellable *, GError **);
    gboolean (*e_book_client_modify_contact_sync)(EBookClient *, EContact *, guint32 flags, GCancellable *, GError **);
    gboolean (*e_book_client_remove_contact_by_uid_sync)(EBookClient *, const gchar *uid, guint32 flags,
                                                         GCancellable *, GError **);
    gboolean (*e_book_client_get_view_sync)(EBookClient *, const gchar *sexp, EBookClientView **out, GCancellable *,
                                            GError **);
    void (*e_book_client_view_start)(EBookClientView *, GError **);
    EContact *(*e_contact_new_from_vcard)(const gchar *);
    gchar *(*e_vcard_to_string)(EVCard *, int format);

    // libical-glib
    ICalComponent *(*i_cal_component_new_from_string)(const gchar *);
    gchar *(*i_cal_component_as_ical_string)(ICalComponent *);
    const gchar *(*i_cal_component_get_uid)(ICalComponent *);
    ICalTime *(*i_cal_component_get_recurrenceid)(ICalComponent *);
    ICalTimezone *(*i_cal_timezone_get_builtin_timezone)(const gchar *location);
    ICalTimezone *(*i_cal_timezone_get_utc_timezone)();
    const gchar *(*i_cal_timezone_get_tzid)(ICalTimezone *);
    time_t (*i_cal_time_as_timet_with_zone)(const ICalTime *, const ICalTimezone *);
    gboolean (*i_cal_time_is_date)(const ICalTime *);
    gboolean (*i_cal_time_is_utc)(const ICalTime *);
    ICalTimezone *(*i_cal_time_get_timezone)(const ICalTime *);
    gint (*i_cal_time_get_year)(const ICalTime *);
    gint (*i_cal_time_get_month)(const ICalTime *);
    gint (*i_cal_time_get_day)(const ICalTime *);
};

// Loads the libraries the first time; false (and error() says why) where they are missing.
bool load();
const Api &api();
QString error();

// The session's registry of sources (calendars, lists, address books, accounts), shared by
// everything in the program; null if it cannot be reached.
ESourceRegistry *registry();

// A GError's message, and the error freed.
QString take(GError *&error);
QString fromUtf8Free(gchar *text);

// The computer's time zone as libical knows it (Europe/London...), never null once loaded.
ICalTimezone *localZone();
// Its TZID, as written in events made here ("/freeassociation.sourceforge.net/Europe/London").
QString localZoneId();
}

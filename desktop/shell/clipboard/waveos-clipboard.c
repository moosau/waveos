/*
 * The clipboard, for the shell's clipboard history (src/Clipboard.cpp).
 *
 *     waveos-clipboard watch [folder]
 *                              prints the text of every copy, each followed by an ASCII
 *                              record separator (0x1e), as copies are made. A copy of a
 *                              picture (where a folder is given) is written to a file of
 *                              its own there, and its path is printed after an ASCII group
 *                              separator (0x1d) in place of text.
 *     waveos-clipboard copy [type]
 *                              puts what it reads from its input on the clipboard, as text
 *                              or as the type given (image/png), and stays in the
 *                              background to give it to whoever pastes
 *
 * Through the ext-data-control protocol, which KWin offers (wl-clipboard as Ubuntu has
 * it speaks only the older wlroots one). A copy that a password manager marks as secret
 * (x-kde-passwordManagerHint) is not printed.
 */

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include <wayland-client.h>

#include "ext-data-control-v1-client-protocol.h"

static struct wl_seat *seat;
static struct ext_data_control_manager_v1 *manager;
static struct wl_display *display;

/* ---- Watching ------------------------------------------------------------------------ */

struct offer {
    int rank;      /* how good the best text type on offer is; 0 for none */
    int secret;
    char mime[64];
    int imageRank; /* and the best picture's: PNG before JPEG before any other */
    char image[64];
};

/* Where pictures copied are written, given to watch. */
static const char *pictures;
/* A picture larger than this is not kept. */
#define LARGEST_PICTURE (32 * 1024 * 1024)

static void offer_type(void *data, struct ext_data_control_offer_v1 *offer, const char *mime)
{
    (void)offer;
    struct offer *info = data;
    if (strstr(mime, "passwordManagerHint")) {
        info->secret = 1;
    }
    int rank = strcmp(mime, "text/plain;charset=utf-8") == 0 ? 4
        : strcmp(mime, "UTF8_STRING") == 0                   ? 3
        : strcmp(mime, "text/plain") == 0                    ? 2
        : strcmp(mime, "STRING") == 0 || strcmp(mime, "TEXT") == 0 ? 1
                                                             : 0;
    if (rank > info->rank) {
        info->rank = rank;
        snprintf(info->mime, sizeof info->mime, "%s", mime);
    }
    const int imageRank = strcmp(mime, "image/png") == 0 ? 3
        : strcmp(mime, "image/jpeg") == 0                 ? 2
        : strncmp(mime, "image/", 6) == 0                 ? 1
                                                          : 0;
    if (imageRank > info->imageRank) {
        info->imageRank = imageRank;
        snprintf(info->image, sizeof info->image, "%s", mime);
    }
}

/* Reads what is offered as mime into out (a file), up to most bytes; 0 when it was
 * all read. */
static int receive(struct ext_data_control_offer_v1 *offer, const char *mime, FILE *out, size_t most)
{
    int ends[2];
    if (pipe(ends) != 0) {
        return -1;
    }
    ext_data_control_offer_v1_receive(offer, mime, ends[1]);
    close(ends[1]);
    wl_display_flush(display);
    char buffer[8192];
    size_t total = 0;
    int result = 0;
    ssize_t got;
    while ((got = read(ends[0], buffer, sizeof buffer)) != 0) {
        if (got < 0) {
            if (errno == EINTR) {
                continue;
            }
            result = -1;
            break;
        }
        total += (size_t)got;
        if (total > most) {
            result = -1;
            break;
        }
        fwrite(buffer, 1, (size_t)got, out);
    }
    close(ends[0]);
    return result;
}

static const struct ext_data_control_offer_v1_listener offer_listener = {
    .offer = offer_type,
};
static struct ext_data_control_offer_v1 *shown;

static void device_offer(void *data, struct ext_data_control_device_v1 *device, struct ext_data_control_offer_v1 *offer)
{
    (void)data;
    (void)device;
    struct offer *info = calloc(1, sizeof *info);
    ext_data_control_offer_v1_add_listener(offer, &offer_listener, info);
}

static void forget(struct ext_data_control_offer_v1 *offer)
{
    if (offer) {
        free(ext_data_control_offer_v1_get_user_data(offer));
        ext_data_control_offer_v1_destroy(offer);
    }
}

static void device_selection(void *data, struct ext_data_control_device_v1 *device, struct ext_data_control_offer_v1 *offer)
{
    (void)device;
    const int watching = *(int *)data;
    forget(shown);
    shown = offer;
    if (!offer || !watching) {
        return;
    }
    struct offer *info = ext_data_control_offer_v1_get_user_data(offer);
    if (info->secret) {
        return;
    }
    /* A picture, where one is offered: into a file of its own, named for when it came. */
    if (info->imageRank > 0 && pictures) {
        struct timespec now;
        clock_gettime(CLOCK_REALTIME, &now);
        const char *ending = strcmp(info->image, "image/png") == 0 ? "png"
            : strcmp(info->image, "image/jpeg") == 0                ? "jpg"
                                                                    : info->image + 6;
        char path[1024];
        snprintf(path, sizeof path, "%s/%lld.%s", pictures, (long long)now.tv_sec * 1000 + now.tv_nsec / 1000000, ending);
        const int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
        FILE *out = fd >= 0 ? fdopen(fd, "wb") : NULL;
        if (out) {
            const int failed = receive(offer, info->image, out, LARGEST_PICTURE);
            fclose(out);
            if (failed == 0) {
                fputc(0x1d, stdout);
                fputs(path, stdout);
                fputc(0x1e, stdout);
                fflush(stdout);
                return;
            }
            unlink(path);
        }
    }
    if (info->rank == 0) {
        return;
    }
    receive(offer, info->mime, stdout, (size_t)-1);
    fputc(0x1e, stdout);
    fflush(stdout);
}

static void device_finished(void *data, struct ext_data_control_device_v1 *device)
{
    (void)data;
    (void)device;
    exit(0);
}

static void device_primary(void *data, struct ext_data_control_device_v1 *device, struct ext_data_control_offer_v1 *offer)
{
    (void)data;
    (void)device;
    forget(offer);
}

static const struct ext_data_control_device_v1_listener device_listener = {
    .data_offer = device_offer,
    .selection = device_selection,
    .finished = device_finished,
    .primary_selection = device_primary,
};

/* ---- Copying ------------------------------------------------------------------------- */

static char *copied;
static size_t copied_size;

static void source_send(void *data, struct ext_data_control_source_v1 *source, const char *mime, int fd)
{
    (void)data;
    (void)source;
    (void)mime;
    size_t done = 0;
    while (done < copied_size) {
        ssize_t wrote = write(fd, copied + done, copied_size - done);
        if (wrote < 0) {
            if (errno == EINTR) {
                continue;
            }
            break;
        }
        done += (size_t)wrote;
    }
    close(fd);
}

static void source_cancelled(void *data, struct ext_data_control_source_v1 *source)
{
    (void)data;
    (void)source;
    /* Something else was copied: nothing left to give. */
    exit(0);
}

static const struct ext_data_control_source_v1_listener source_listener = {
    .send = source_send,
    .cancelled = source_cancelled,
};

/* ---- Finding the seat and the protocol ----------------------------------------------- */

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version)
{
    (void)data;
    (void)version;
    if (strcmp(interface, wl_seat_interface.name) == 0 && !seat) {
        seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
    } else if (strcmp(interface, ext_data_control_manager_v1_interface.name) == 0) {
        manager = wl_registry_bind(registry, name, &ext_data_control_manager_v1_interface, 1);
    }
}

static void global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener registry_listener = {
    .global = global,
    .global_remove = global_remove,
};

/*
 * One watcher for a display at a time. A watcher holds a lock on a file in the session's
 * runtime directory, with its process number in it, for as long as it runs. One that finds
 * the lock taken is a new shell's: the old watcher belonged to a shell that has gone (it
 * prints to no one), so it is told to end, and the new one takes the lock once it has.
 */
static void watch_alone(void)
{
    const char *runtime = getenv("XDG_RUNTIME_DIR");
    const char *wayland = getenv("WAYLAND_DISPLAY");
    if (!runtime) {
        return;
    }
    char path[512];
    snprintf(path, sizeof path, "%s/waveos-clipboard-%s.pid", runtime, wayland ? wayland : "wayland-0");
    const int fd = open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (fd < 0) {
        return;
    }
    if (flock(fd, LOCK_EX | LOCK_NB) != 0) {
        char held[32] = {0};
        if (pread(fd, held, sizeof held - 1, 0) > 0) {
            const pid_t old = (pid_t)atoi(held);
            if (old > 1 && old != getpid()) {
                kill(old, SIGTERM);
            }
        }
        /* It goes within a moment; waiting longer than that, this one starts anyway. */
        for (int tries = 0; tries < 40 && flock(fd, LOCK_EX | LOCK_NB) != 0; ++tries) {
            usleep(50000);
        }
    }
    char mine[32];
    const int length = snprintf(mine, sizeof mine, "%d\n", (int)getpid());
    if (ftruncate(fd, 0) == 0) {
        pwrite(fd, mine, (size_t)length, 0);
    }
    /* The descriptor stays open, and the lock held, until the watcher ends. */
}

int main(int argc, char **argv)
{
    const int watching = argc > 1 && strcmp(argv[1], "watch") == 0;
    const int copying = argc > 1 && strcmp(argv[1], "copy") == 0;
    if (!watching && !copying) {
        fprintf(stderr, "usage: %s watch [folder] | copy [type]\n", argv[0]);
        return 2;
    }
    if (watching && argc > 2) {
        pictures = argv[2];
        mkdir(pictures, 0700);
    }
    /* What is put on the clipboard: text, or one type given (a picture). */
    const char *given = copying && argc > 2 ? argv[2] : NULL;
    if (watching) {
        watch_alone();
    }
    if (copying) {
        size_t room = 4096;
        copied = malloc(room);
        ssize_t got;
        while ((got = read(STDIN_FILENO, copied + copied_size, room - copied_size)) > 0) {
            copied_size += (size_t)got;
            if (copied_size == room) {
                room *= 2;
                copied = realloc(copied, room);
            }
        }
    }

    display = wl_display_connect(NULL);
    if (!display) {
        fprintf(stderr, "no Wayland display\n");
        return 1;
    }
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    wl_display_roundtrip(display);
    if (!seat || !manager) {
        fprintf(stderr, "the compositor offers no ext-data-control\n");
        return 1;
    }

    struct ext_data_control_device_v1 *device = ext_data_control_manager_v1_get_data_device(manager, seat);
    static int mode;
    mode = watching;
    ext_data_control_device_v1_add_listener(device, &device_listener, &mode);

    if (copying) {
        struct ext_data_control_source_v1 *source = ext_data_control_manager_v1_create_data_source(manager);
        ext_data_control_source_v1_add_listener(source, &source_listener, NULL);
        const char *types[] = {"text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT"};
        if (given) {
            ext_data_control_source_v1_offer(source, given);
        } else {
            for (size_t i = 0; i < sizeof types / sizeof *types; ++i) {
                ext_data_control_source_v1_offer(source, types[i]);
            }
        }
        ext_data_control_device_v1_set_selection(device, source);
        wl_display_roundtrip(display);
        /* Stay to answer pastes, without holding up whoever started it. */
        if (fork() > 0) {
            return 0;
        }
        setsid();
        close(STDIN_FILENO);
        close(STDOUT_FILENO);
        close(STDERR_FILENO);
    }

    while (wl_display_dispatch(display) != -1) {
    }
    return 0;
}

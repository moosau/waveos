// Takes the keyboard and pointer given to the second screen for itself, and plays what
// they do into that screen's desktop and no other. The main desktop stops hearing them
// for as long as this runs; when it ends, for any reason, they go back.
//
//   waveos-screens-input <width> <height> <eventN>...
//
// WAYLAND_DISPLAY names the second desktop; width and height are its size, which a
// pointer that reports positions rather than movements is scaled to.
//
//   waveos-screens-input --give <eventN>
//
// Opens and grabs the one device and sends it, over the socket that is its standard
// input, to the second desktop's window manager, which reads it with libinput (see
// ../seat). The grab goes with it: the main desktop does not hear the device until the
// window manager closes it. This is the usual way; playing into the desktop is what is
// left when that window manager cannot take devices itself.
//
// Installed setgid input, which is what lets it open the devices. That is given up as
// soon as they are open, before anything else is done.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <limits.h>
#include <pwd.h>
#include <systemd/sd-login.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>
#include <wayland-client.h>

#include "fake-input-client-protocol.h"

#define MAX_DEVICES 8
// What one notch of a wheel scrolls by, as the desktop counts it.
#define WHEEL_STEP 15

struct device {
    int fd;
    // A tablet or a touch screen: it says where the pointer is, not how far it moved.
    bool absolute;
    struct input_absinfo range_x, range_y;
    int x, y;
    int moved_x, moved_y;
    bool placed;
};

static struct org_kde_kwin_fake_input *desktop;

static void global_added(void *data, struct wl_registry *registry, uint32_t name, const char *interface,
                         uint32_t version)
{
    (void)data;
    if (strcmp(interface, org_kde_kwin_fake_input_interface.name) == 0) {
        // 4 is the first version that takes keys.
        desktop = wl_registry_bind(registry, name, &org_kde_kwin_fake_input_interface, version < 4 ? version : 4);
    }
}

static void global_removed(void *data, struct wl_registry *registry, uint32_t name)
{
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener registry_listener = {global_added, global_removed};

// Only a device's own name is taken, never a path: this runs with a group the caller
// does not have.
static bool is_device_name(const char *name)
{
    if (strncmp(name, "event", 5) != 0 || name[5] == '\0') {
        return false;
    }
    for (const char *digit = name + 5; *digit; digit++) {
        if (*digit < '0' || *digit > '9') {
            return false;
        }
    }
    return true;
}

// The device a node is part of, as a directory under /sys: the USB device, or the
// Bluetooth device behind the adapter. Empty for anything built in.
static void physical(const char *name, char *out, size_t size)
{
    out[0] = '\0';
    char link[96];
    char path[PATH_MAX];
    snprintf(link, sizeof link, "/sys/class/input/%s/device", name);
    if (!realpath(link, path)) {
        return;
    }
#ifdef WAVEOS_SCREENS_TEST_VIRTUAL
    // Only for testing in a virtual machine, where a pen with pressure can be made with
    // uinput but not plugged in: such a device is its own whole. Never built for use.
    if (strstr(path, "/devices/virtual/input/")) {
        snprintf(out, size, "%s", path);
        return;
    }
#endif
    if (!strstr(path, "/usb") && !strstr(path, "/bluetooth/")) {
        return;
    }
    for (char *slash = strrchr(path, '/'); slash && slash != path; slash = strrchr(path, '/')) {
        const char *part = slash + 1;
        // hci0:256 is one Bluetooth device; the USB device above it is the adapter.
        const bool bluetooth = strncmp(part, "hci", 3) == 0 && strchr(part, ':');
        // 1-10 is a USB device; 1-10:1.0 one of its interfaces.
        const bool usb = part[0] >= '0' && part[0] <= '9' && strchr(part, '-') && !strchr(part, ':');
        if (bluetooth || usb) {
            snprintf(out, size, "%s", path);
            return;
        }
        *slash = '\0';
    }
}

// Whether the person running this may have the device: their session is the one in
// front of the screen, the device is plugged in rather than built in, and it is one they
// gave the second screen in their own settings (or part of the same tablet). Without
// this, anything could ask for the built-in keyboard and read every key.
static bool allowed(const char *name)
{
    char *state = NULL;
    const bool active = sd_uid_get_state(getuid(), &state) >= 0 && state && strcmp(state, "active") == 0;
    free(state);
    if (!active) {
        fprintf(stderr, "waveos-screens-input: only the person at the computer may take its devices\n");
        return false;
    }
    char whole[PATH_MAX];
    physical(name, whole, sizeof whole);
    if (!whole[0]) {
        fprintf(stderr, "waveos-screens-input: %s is built in, and stays with the main screen\n", name);
        return false;
    }
    const struct passwd *account = getpwuid(getuid());
    if (!account) {
        return false;
    }
    char conf[PATH_MAX];
    snprintf(conf, sizeof conf, "%s/.config/waveos/screens.conf", account->pw_dir);
    FILE *file = fopen(conf, "re");
    if (!file) {
        return false;
    }
    bool found = false;
    char line[512];
    while (!found && fgets(line, sizeof line, file)) {
        line[strcspn(line, "\n")] = '\0';
        const char *id = NULL;
        if (strncmp(line, "keyboard=", 9) == 0 || strncmp(line, "pointer=", 8) == 0 || strncmp(line, "pen=", 4) == 0) {
            id = strchr(line, '=') + 1;
        }
        if (!id || !*id || strstr(id, "..") || id[0] == '/') {
            continue;
        }
        char link[PATH_MAX];
        char node[PATH_MAX];
        snprintf(link, sizeof link, "/dev/input/%s", id);
        if (!realpath(link, node)) {
            continue;
        }
        const char *assigned = strrchr(node, '/') + 1;
        if (strcmp(assigned, name) == 0) {
            found = true;
            break;
        }
        char other[PATH_MAX];
        physical(assigned, other, sizeof other);
        found = other[0] && strcmp(other, whole) == 0;
    }
    fclose(file);
    if (!found) {
        fprintf(stderr, "waveos-screens-input: %s is not given to the second screen\n", name);
    }
    return found;
}

static bool bit_is_set(const unsigned long *bits, unsigned bit)
{
    return (bits[bit / (8 * sizeof(unsigned long))] >> (bit % (8 * sizeof(unsigned long)))) & 1UL;
}

// A mouse reports how far it moved. A pen or a touch screen reports where it is.
// Some mice also advertise positions; trusting those jumps the pointer off the screen.
static bool reports_movement(int fd)
{
    unsigned long bits[(REL_MAX / (8 * sizeof(unsigned long))) + 1];
    memset(bits, 0, sizeof bits);
    if (ioctl(fd, EVIOCGBIT(EV_REL, sizeof bits), bits) < 0) {
        return false;
    }
    return bit_is_set(bits, REL_X) && bit_is_set(bits, REL_Y);
}

static bool open_device(struct device *device, const char *name)
{
    if (!allowed(name)) {
        return false;
    }
    char path[64];
    snprintf(path, sizeof path, "/dev/input/%s", name);
    device->fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (device->fd < 0) {
        fprintf(stderr, "waveos-screens-input: %s: %s\n", path, strerror(errno));
        return false;
    }
    // From here the main desktop no longer hears this device.
    if (ioctl(device->fd, EVIOCGRAB, 1) < 0) {
        fprintf(stderr, "waveos-screens-input: %s is already taken: %s\n", path, strerror(errno));
        close(device->fd);
        return false;
    }
    device->absolute = !reports_movement(device->fd)
        && ioctl(device->fd, EVIOCGABS(ABS_X), &device->range_x) == 0
        && ioctl(device->fd, EVIOCGABS(ABS_Y), &device->range_y) == 0
        && device->range_x.maximum > device->range_x.minimum
        && device->range_y.maximum > device->range_y.minimum;
    return true;
}

static double scaled(int value, const struct input_absinfo *range, int size)
{
    return (double)(value - range->minimum) / (range->maximum - range->minimum) * size;
}

static void play(struct device *device, const struct input_event *event, int width, int height)
{
    switch (event->type) {
    case EV_REL:
        if (event->code == REL_X) {
            device->moved_x += event->value;
        } else if (event->code == REL_Y) {
            device->moved_y += event->value;
        } else if (event->code == REL_WHEEL) {
            // A wheel turned away from the hand counts up; the desktop scrolls down on up.
            org_kde_kwin_fake_input_axis(desktop, WL_POINTER_AXIS_VERTICAL_SCROLL,
                                         wl_fixed_from_int(-event->value * WHEEL_STEP));
        } else if (event->code == REL_HWHEEL) {
            org_kde_kwin_fake_input_axis(desktop, WL_POINTER_AXIS_HORIZONTAL_SCROLL,
                                         wl_fixed_from_int(event->value * WHEEL_STEP));
        }
        break;
    case EV_ABS:
        if (event->code == ABS_X) {
            device->x = event->value;
            device->placed = true;
        } else if (event->code == ABS_Y) {
            device->y = event->value;
            device->placed = true;
        }
        break;
    case EV_KEY:
        // 2 is a key repeating itself, which the desktop does on its own.
        if (event->value != 0 && event->value != 1) {
            break;
        }
        // A pen or a touch screen clicks with its tip, not with a mouse button.
        if (event->code == BTN_TOUCH || event->code == BTN_STYLUS) {
            org_kde_kwin_fake_input_button(desktop, BTN_LEFT, event->value);
        } else if (event->code >= BTN_MOUSE && event->code < BTN_JOYSTICK) {
            org_kde_kwin_fake_input_button(desktop, event->code, event->value);
        } else if (event->code < BTN_MISC || event->code >= KEY_OK) {
            org_kde_kwin_fake_input_keyboard_key(desktop, event->code, event->value);
        }
        break;
    case EV_SYN:
        if (device->moved_x != 0 || device->moved_y != 0) {
            org_kde_kwin_fake_input_pointer_motion(desktop, wl_fixed_from_int(device->moved_x),
                                                   wl_fixed_from_int(device->moved_y));
            device->moved_x = 0;
            device->moved_y = 0;
        }
        if (device->absolute && device->placed) {
            org_kde_kwin_fake_input_pointer_motion_absolute(
                desktop, wl_fixed_from_double(scaled(device->x, &device->range_x, width)),
                wl_fixed_from_double(scaled(device->y, &device->range_y, height)));
            device->placed = false;
        }
        break;
    }
}

// --give: the device, grabbed, to whoever is at the other end of standard input.
static int give(const char *name)
{
    if (!is_device_name(name)) {
        fprintf(stderr, "waveos-screens-input: %s is not a device name like event7\n", name);
        return 2;
    }
    if (!allowed(name)) {
        return 1;
    }
    char path[64];
    snprintf(path, sizeof path, "/dev/input/%s", name);
    // libinput sets a keyboard's lights, which needs it open for writing.
    int fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    }
    if (fd < 0) {
        fprintf(stderr, "waveos-screens-input: %s: %s\n", path, strerror(errno));
        return 1;
    }
    if (setresgid(getgid(), getgid(), getgid()) != 0) {
        return 1;
    }
    // Only an input device, never another file that happens to be named like one.
    struct stat about;
    if (fstat(fd, &about) != 0 || !S_ISCHR(about.st_mode) || major(about.st_rdev) != 13) {
        fprintf(stderr, "waveos-screens-input: %s is not an input device\n", path);
        return 1;
    }
    if (ioctl(fd, EVIOCGRAB, 1) < 0) {
        fprintf(stderr, "waveos-screens-input: %s is already taken: %s\n", path, strerror(errno));
        return 1;
    }

    char byte = 0;
    struct iovec io = {&byte, 1};
    char control[CMSG_SPACE(sizeof fd)];
    memset(control, 0, sizeof control);
    struct msghdr message = {0};
    message.msg_iov = &io;
    message.msg_iovlen = 1;
    message.msg_control = control;
    message.msg_controllen = sizeof control;
    struct cmsghdr *header = CMSG_FIRSTHDR(&message);
    header->cmsg_level = SOL_SOCKET;
    header->cmsg_type = SCM_RIGHTS;
    header->cmsg_len = CMSG_LEN(sizeof fd);
    memcpy(CMSG_DATA(header), &fd, sizeof fd);
    if (sendmsg(STDIN_FILENO, &message, MSG_NOSIGNAL) != 1) {
        fprintf(stderr, "waveos-screens-input: could not hand %s over: %s\n", path, strerror(errno));
        return 1;
    }
    return 0;
}

int main(int argc, char **argv)
{
    if (argc == 3 && strcmp(argv[1], "--give") == 0) {
        return give(argv[2]);
    }
    if (argc < 4 || argc - 3 > MAX_DEVICES) {
        fprintf(stderr, "usage: waveos-screens-input <width> <height> <eventN>...\n");
        return 2;
    }
    const int width = atoi(argv[1]);
    const int height = atoi(argv[2]);

    struct device devices[MAX_DEVICES] = {0};
    int count = 0;
    for (int i = 3; i < argc; i++) {
        if (!is_device_name(argv[i])) {
            fprintf(stderr, "waveos-screens-input: %s is not a device name like event7\n", argv[i]);
            continue;
        }
        if (open_device(&devices[count], argv[i])) {
            count++;
        }
    }

    // The devices are open; the group that opened them is not needed again. Without the
    // second line the desktop could not see which program this is, and would refuse it.
    if (setresgid(getgid(), getgid(), getgid()) != 0) {
        return 1;
    }
    prctl(PR_SET_DUMPABLE, 1);

    if (count == 0 || width <= 0 || height <= 0) {
        return 1;
    }

    struct wl_display *display = wl_display_connect(NULL);
    if (!display) {
        fprintf(stderr, "waveos-screens-input: the second desktop is not there\n");
        return 1;
    }
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    wl_display_roundtrip(display);
    if (!desktop || org_kde_kwin_fake_input_get_version(desktop) < 4) {
        fprintf(stderr, "waveos-screens-input: the second desktop does not take input from programs\n");
        return 1;
    }
    org_kde_kwin_fake_input_authenticate(desktop, "WaveOS", "the keyboard and pointer of the second screen");

    struct pollfd watched[MAX_DEVICES + 1];
    watched[0].fd = wl_display_get_fd(display);
    watched[0].events = POLLIN;
    for (int i = 0; i < count; i++) {
        watched[i + 1].fd = devices[i].fd;
        watched[i + 1].events = POLLIN;
    }

    int open_devices = count;
    while (open_devices > 0) {
        // Reading is done this way round because wl_display_dispatch would wait for the
        // desktop to say something to this program, and it never has anything to say.
        while (wl_display_prepare_read(display) != 0) {
            wl_display_dispatch_pending(display);
        }
        if (wl_display_flush(display) < 0 && errno != EAGAIN) {
            wl_display_cancel_read(display);
            break;
        }
        if (poll(watched, count + 1, -1) < 0) {
            wl_display_cancel_read(display);
            if (errno == EINTR) {
                continue;
            }
            break;
        }
        if (watched[0].revents & POLLIN) {
            if (wl_display_read_events(display) < 0) {
                break;
            }
            wl_display_dispatch_pending(display);
        } else {
            wl_display_cancel_read(display);
        }
        // The desktop has gone.
        if (watched[0].revents & (POLLHUP | POLLERR)) {
            break;
        }
        for (int i = 0; i < count; i++) {
            if (watched[i + 1].revents == 0) {
                continue;
            }
            struct input_event events[64];
            ssize_t got;
            while ((got = read(devices[i].fd, events, sizeof events)) > 0) {
                for (size_t n = 0; n < got / sizeof events[0]; n++) {
                    play(&devices[i], &events[n], width, height);
                }
            }
            // Unplugged.
            if (got == 0 || (errno != EAGAIN && errno != EINTR)) {
                close(devices[i].fd);
                watched[i + 1].fd = -1;
                open_devices--;
            }
        }
    }
    return 0;
}

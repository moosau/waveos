#!/usr/bin/env python3
"""Pretends to be the hardware a virtual machine lacks, so Settings' pages for it can be
tried: a trackpad, a pen tablet and a game controller (made with the kernel's uinput, so
KWin and libinput take them for real ones), a printer on the network that needs no driver
(CUPS's ippeveprinter), a scanner (SANE's test backend) and Bluetooth (BlueZ's virtual
controllers: one is the computer's adapter, the other a device nearby to pair with).

For testing in the VM only; nothing of WaveOS installs or uses it.

    sudo python3 scripts/fake-hardware.py      # runs until stopped with Ctrl+C or a kill

Needs python3-evdev, cups-ipp-utils and bluez-test-tools.
"""

import os
import shutil
import signal
import subprocess
import sys
import time

from evdev import AbsInfo, UInput, ecodes as e

# The account whose session gets the printer; ippeveprinter is not run as root.
USER = os.environ.get("SUDO_USER", "waveos")
PRINTER_NAME = "WaveOS Test Printer"
NEARBY_NAME = "WaveOS Test Headphones"
SANE_BACKENDS = "/etc/sane.d/dll.conf"


def touchpad():
    # A clickpad as a laptop has: two-finger and corner clicks, tapping, scrolling.
    return UInput(
        {
            e.EV_KEY: [e.BTN_LEFT, e.BTN_TOUCH, e.BTN_TOOL_FINGER, e.BTN_TOOL_DOUBLETAP, e.BTN_TOOL_TRIPLETAP],
            e.EV_ABS: [
                (e.ABS_X, AbsInfo(0, 0, 1200, 0, 0, 12)),
                (e.ABS_Y, AbsInfo(0, 0, 800, 0, 0, 12)),
                (e.ABS_MT_SLOT, AbsInfo(0, 0, 4, 0, 0, 0)),
                (e.ABS_MT_TRACKING_ID, AbsInfo(0, 0, 65535, 0, 0, 0)),
                (e.ABS_MT_POSITION_X, AbsInfo(0, 0, 1200, 0, 0, 12)),
                (e.ABS_MT_POSITION_Y, AbsInfo(0, 0, 800, 0, 0, 12)),
            ],
        },
        name="WaveOS Test Trackpad",
        vendor=0x4D4F,
        product=0x0001,
        bustype=e.BUS_I2C,
        input_props=[e.INPUT_PROP_POINTER, e.INPUT_PROP_BUTTONPAD],
    )


def tablet():
    # A pen tablet with pressure and tilt, the kind drawn with in Krita.
    return UInput(
        {
            e.EV_KEY: [e.BTN_TOOL_PEN, e.BTN_TOOL_RUBBER, e.BTN_TOUCH, e.BTN_STYLUS, e.BTN_STYLUS2],
            e.EV_ABS: [
                (e.ABS_X, AbsInfo(0, 0, 32767, 0, 0, 200)),
                (e.ABS_Y, AbsInfo(0, 0, 20000, 0, 0, 200)),
                (e.ABS_PRESSURE, AbsInfo(0, 0, 8191, 0, 0, 0)),
                (e.ABS_TILT_X, AbsInfo(0, -64, 63, 0, 0, 0)),
                (e.ABS_TILT_Y, AbsInfo(0, -64, 63, 0, 0, 0)),
            ],
        },
        name="WaveOS Test Pen Tablet",
        vendor=0x4D4F,
        product=0x0002,
        bustype=e.BUS_USB,
    )


def gamepad():
    # A controller with a game controller's buttons and sticks; the kernel gives it a
    # joystick handle and no mouse one.
    stick = AbsInfo(0, -32768, 32767, 16, 128, 0)
    trigger = AbsInfo(0, 0, 255, 0, 0, 0)
    hat = AbsInfo(0, -1, 1, 0, 0, 0)
    return UInput(
        {
            e.EV_KEY: [e.BTN_SOUTH, e.BTN_EAST, e.BTN_NORTH, e.BTN_WEST, e.BTN_TL, e.BTN_TR,
                       e.BTN_SELECT, e.BTN_START, e.BTN_MODE, e.BTN_THUMBL, e.BTN_THUMBR],
            e.EV_ABS: [(e.ABS_X, stick), (e.ABS_Y, stick), (e.ABS_RX, stick), (e.ABS_RY, stick),
                       (e.ABS_Z, trigger), (e.ABS_RZ, trigger), (e.ABS_HAT0X, hat), (e.ABS_HAT0Y, hat)],
        },
        name="WaveOS Test Game Controller",
        vendor=0x4D4F,
        product=0x0003,
        bustype=e.BUS_USB,
    )


def scanner_on():
    with open(SANE_BACKENDS) as f:
        lines = f.read().splitlines()
    if "test" not in [line.strip() for line in lines]:
        with open(SANE_BACKENDS, "a") as f:
            f.write("\n# Added by WaveOS scripts/fake-hardware.py, for testing only.\ntest\n")


def scanner_off():
    with open(SANE_BACKENDS) as f:
        text = f.read()
    text = text.replace("\n# Added by WaveOS scripts/fake-hardware.py, for testing only.\ntest\n", "\n")
    with open(SANE_BACKENDS, "w") as f:
        f.write(text)


def printer():
    # An IPP Everywhere printer, announced on the network as a network printer is.
    return subprocess.Popen(
        ["runuser", "-u", USER, "--", "ippeveprinter", "-p", "8631",
         "-f", "application/pdf,image/pwg-raster,image/urf", PRINTER_NAME],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def bluetooth():
    # Two virtual controllers on one virtual radio: the first is the computer's, the
    # second is made visible, as a device in pairing mode is.
    subprocess.run(["modprobe", "hci_vhci"], check=False)
    before = set(os.listdir("/sys/class/bluetooth")) if os.path.isdir("/sys/class/bluetooth") else set()
    process = subprocess.Popen(["btvirt", "-l2"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["systemctl", "restart", "bluetooth"], check=False)
    for _ in range(40):
        now = set(os.listdir("/sys/class/bluetooth")) if os.path.isdir("/sys/class/bluetooth") else set()
        if len(now - before) >= 2:
            break
        time.sleep(0.25)
    time.sleep(2)
    # The second controller gets a device's name and is made visible and pairable, as a
    # device in pairing mode is.
    adapters = sorted(name for name in os.listdir("/sys/class/bluetooth") if ":" not in name)
    if len(adapters) >= 2:
        path = "/org/bluez/" + adapters[-1]
        for prop, kind, value in (("Alias", "s", NEARBY_NAME), ("Powered", "b", "true"),
                                  ("Pairable", "b", "true"), ("DiscoverableTimeout", "u", "0"),
                                  ("Discoverable", "b", "true")):
            subprocess.run(["busctl", "set-property", "org.bluez", path, "org.bluez.Adapter1", prop, kind, value], check=False)
    return process


def main():
    if os.geteuid() != 0:
        sys.exit("run as root: sudo python3 scripts/fake-hardware.py")
    for tool in ("ippeveprinter", "btvirt"):
        if not shutil.which(tool):
            sys.exit(tool + " is missing; install cups-ipp-utils and bluez-test-tools")

    devices = [touchpad(), tablet(), gamepad()]
    scanner_on()
    printing = printer()
    radio = bluetooth()
    print("Pretending: trackpad, pen tablet, game controller, " + PRINTER_NAME + ", a test scanner, "
          "and Bluetooth with \"" + NEARBY_NAME + "\" nearby. Ctrl+C to stop.", flush=True)

    def stop(*_):
        for process in (printing, radio):
            process.terminate()
        for device in devices:
            device.close()
        scanner_off()
        subprocess.run(["systemctl", "restart", "bluetooth"], check=False)
        sys.exit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    while True:
        time.sleep(3600)


if __name__ == "__main__":
    main()

#!/usr/bin/python3
# For testing the separate screen in a virtual machine: a pen tablet made with uinput,
# which draws a short stroke with rising pressure each time it is sent a line on its
# standard input, and says when it is ready. Needs python3-evdev, and root.
#
#   sudo python3 fake-pen.py
import sys
import time

from evdev import AbsInfo, UInput, ecodes as e

CAPS = {
    e.EV_KEY: [e.BTN_TOOL_PEN, e.BTN_TOUCH, e.BTN_STYLUS, e.BTN_STYLUS2],
    e.EV_ABS: [
        (e.ABS_X, AbsInfo(0, 0, 32767, 0, 0, 200)),
        (e.ABS_Y, AbsInfo(0, 0, 32767, 0, 0, 200)),
        (e.ABS_PRESSURE, AbsInfo(0, 0, 8191, 0, 0, 0)),
        (e.ABS_TILT_X, AbsInfo(0, -60, 60, 0, 0, 0)),
        (e.ABS_TILT_Y, AbsInfo(0, -60, 60, 0, 0, 0)),
    ],
}


def stroke(pen):
    pen.write(e.EV_ABS, e.ABS_X, 8000)
    pen.write(e.EV_ABS, e.ABS_Y, 16000)
    pen.write(e.EV_KEY, e.BTN_TOOL_PEN, 1)
    pen.syn()
    time.sleep(0.05)
    pen.write(e.EV_KEY, e.BTN_TOUCH, 1)
    for step in range(1, 21):
        pen.write(e.EV_ABS, e.ABS_X, 8000 + step * 600)
        pen.write(e.EV_ABS, e.ABS_PRESSURE, step * 400)
        pen.write(e.EV_ABS, e.ABS_TILT_X, step)
        pen.syn()
        time.sleep(0.02)
    pen.write(e.EV_ABS, e.ABS_PRESSURE, 0)
    pen.write(e.EV_KEY, e.BTN_TOUCH, 0)
    pen.syn()
    pen.write(e.EV_KEY, e.BTN_TOOL_PEN, 0)
    pen.syn()


def main():
    pen = UInput(CAPS, name="WaveOS Test Pen Tablet", bustype=e.BUS_USB, vendor=0x28BD, product=0x0905,
                 input_props=[e.INPUT_PROP_DIRECT] if "--direct" in sys.argv else [])
    print(pen.device.path, flush=True)
    for _ in sys.stdin:
        stroke(pen)
        print("stroke", flush=True)
    pen.close()


if __name__ == "__main__":
    main()

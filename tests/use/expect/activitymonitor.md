# Activity Monitor

## Checked by run.py

- `activitymonitor.open` Activity Monitor opens, puts its menus in the menu bar, and closes.
- `activitymonitor.tabs` CPU, Memory, Energy, Disk and Network can each be chosen, and the menu ticks the one shown.

## By hand

- A busy program comes to the top of CPU, with a figure near its real one.
  How: Run "yes > /dev/null" in Terminal and compare with top.
- Quit Process ends the one chosen, after asking.
  How: Run "sleep 900", find it with Search, choose it, View > Quit Process.
- A column's heading sorts by it, and again turns the order round.
  How: Click Process Name twice.

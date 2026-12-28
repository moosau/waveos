# A tester that uses WaveOS as a person does

`expect/<app>.md` says how each app and the desktop should behave: first what `run.py` checks
by itself, then what takes judgement, with how to try it by hand.

```sh
python tests/use/run.py                    # all of it, in the VM
python tests/use/run.py calculator shell.lock   # a group (an app, shell, others) or one task
python tests/use/run.py --dry-run          # says every step, touches nothing
python tests/use/run.py --soak 240 shell.overview
python tests/use/test_run.py               # tests the tester, without the VM
tests/use/run.sh                           # what a release runs: all but the tasks it names
```

`WAVEOS_VM_PASSWORD` is needed to log in and to unlock; it is never printed or kept. Nothing
else may use the VM meanwhile: there is one pointer and one keyboard.

The apps run in a home folder and on a session bus made for the run and deleted after it
(`helper.py`), so the user's files, calendars and passwords are not touched. Two things do
reach the user's account: Search opens the user's own Calculator (its settings are put back),
and the minutes count as Screen Time. Tasks that copy leave a copy in the clipboard's history,
so they need `--clipboard`.

What an app shows is read as a screen reader reads it. A word that is not there, or another in its
place, fails the task: the app shows the wrong thing, or keeps it from people who cannot see it.
"In part" means a task left something for the eye, and says why itself (`by_eye`). Now that is
only the browser, a snap, which does not start on the tester's bus. Results, and the screen at each failure, are in `%TEMP%\waveos-use`.

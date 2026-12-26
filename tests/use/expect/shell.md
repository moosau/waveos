# The desktop

## Checked by run.py

- `shell.minimize` A window minimized with Control-M is in the Dock as a picture before the Trash, and a click on the picture brings it back in front.
- `shell.overview` F3 and Control-Up open Overview and close it, and still do after many times and after apps have come and gone. With --soak 240 it is opened over four hours.
- `shell.app-windows` Control-Down spreads out the front app's windows, and again puts them back.
- `shell.search` The Search key, an app's name and Return open that app.
- `shell.type-on-desktop` So does an app's name typed on the bare desktop, with no key before it:
  Search comes, with every letter in it, and KDE's launcher does not.
- `shell.lock` A locked screen stays locked at a wrong password and opens at the account's.
- `shell.notifications` WaveOS's own shell is what shows notifications.

## By hand

- In Overview a click on a window brings that one forward, and windows can be dragged to another desktop.
  How: Four windows open, F3.
- The menu bar has the front app's name and menus, whichever app that is.
  How: Click from one window to another, and on the desktop.
- Control Center's switches do what they say.
  How: Dark Mode, Do Not Disturb, brightness and sound, each on and off.
- An app that crashes is named as in the Dock ("Calculator Quit Unexpectedly", with its icon), never by a file's path.
  How: `kill -SEGV` a Calculator started for it. A program that is no app, or one that runs others (`python3 -c 'import os; os.abort()'`), goes by its file's name alone; one in a folder with a space in its name has its name whole.
- A notification slides in, can be clicked, and is in Notification Center after.
  How: notify-send "Hello" "From the test"; click the date and time.
- Shut Down, Restart and Log Out ask first, and Cancel leaves everything open.
  How: The system menu, each in turn, Cancel.
- A picture of the screen, a window and a part is saved, and can be marked up from its thumbnail.
  How: Super-Shift-3, 4 and 5; look on the Desktop, and take the files away after.
- The Dock grows under the pointer without jumping, and apps can be put in, moved and taken out.
  How: Move slowly along it; drag.
- Windows open at logging out are back after logging in.
  How: Three apps, Log Out with the box ticked, log in.
- Force Quit lists the running apps and ends the one chosen.
  How: Control-Alt-Escape, with Calculator open.

# The terminal as WaveOS sets up Terminal's default profile ("Basic"), measured in a
# recording of it (29-31 s, 2 video pixels to a point): text of 11 points in cells 7 wide
# and 14 tall, set 10 in from the edges of the window; a solid grey block for the cursor
# (#878787), no scroll bar, 80 columns by 24 rows to start with. It uses Hack, which has
# the same width to a letter (0.6 of its size); 8.25 points is
# 11 pixels at 96 dots an inch, and one pixel more between lines makes the 14.
[General]
Name=WaveOS Light
Parent=FALLBACK/
# Terminal's title is the folder, then the shell, then the size ("mar — -zsh — 80×24");
# Konsole has no code for the size, and puts its own name last.
LocalTabTitleFormat=%d — %n
RemoteTabTitleFormat=%h — %n
TerminalColumns=80
TerminalRows=24
TerminalMargin=10
TerminalCenter=false
# The shell, reading WaveOS.bashrc after the account's own ~/.bashrc, for Terminal's plain
# prompt ("user@host folder % ").
Command=/bin/bash --rcfile /usr/share/konsole/WaveOS.bashrc

[Appearance]
ColorScheme=WaveOSLight
Font=Hack,8.25,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
LineSpacing=1

[Cursor Options]
CursorShape=0
UseCustomCursorColor=true
CustomCursorColor=135,135,135
CustomCursorTextColor=255,255,255

[Scrolling]
ScrollBarPosition=2

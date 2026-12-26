# What the shell of a WaveOS terminal reads on starting, in place of ~/.bashrc (the WaveOS
# profiles start bash with --rcfile pointing here; installed as /usr/share/konsole/WaveOS.bashrc).
# Everything in the account's own ~/.bashrc still happens (bash reads /etc/bash.bashrc
# itself before this), and then the prompt becomes Terminal's: "user@host folder % ", in
# the colour of the text, neither bold nor coloured, with # in place of % for root.

if [ -f "$HOME/.bashrc" ]; then
    . "$HOME/.bashrc"
fi

if [ "$(id -u)" -eq 0 ]; then
    PS1='\u@\h \W # '
else
    PS1='\u@\h \W % '
fi

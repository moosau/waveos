# Stand-in faces

`face-1.png` to `face-15.png` are WaveOS's own drawings, made by `make_faces.py` beside
this file: a soft sky, a light and layered waves, one palette each. An account with no
picture of its own is shown one of them, chosen from its name, by the login screen
(`components/Avatar.qml`), the lock screen and the other programs that show an account's
picture (`framework/accounts`, which installs them to `/usr/share/waveos/faces`).

To change them, change the script and run it:

    python3 make_faces.py

Needs numpy and Pillow. The files stay 512 by 512 and keep their names: the count, 15, is
what the name's hash is taken modulo.

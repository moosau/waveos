# Where this came from

- The login and lock-screen interface includes code derived from SilentSDDM by uiriansan
  (<https://github.com/uiriansan/SilentSDDM>), licensed GPL-3.0-or-later; the licence text
  is in `LICENSE-GPL-3.0-or-later.txt` beside this file. It was first imported from
  Ubuntu Budgie's `ubuntu-budgie-login` theme in budgie-artwork (David Mohammed and
  contributors; the project is LGPL-2.1, the upstream theme metadata states GPLv3; the
  LGPL-2.1 text is kept in `LICENSE-LGPL-2.1.txt` beside this file) and has been reworked
  in place for WaveOS: its layout, colours, sizes and motion were measured anew and
  changed, many parts were rewritten, and pictures and icons were replaced. The combined
  WaveOS login theme is distributed under GPL-3.0-or-later.
- `icons/*.svg` are line icons from Lucide 1.52.0 (ISC License; the copyright and
  permission text is in `LICENSE-lucide.txt` beside this file), except `icons/bolt.svg`,
  which is WaveOS's own drawing.
- `icons/sessions/*.svg` are the marks of the desktop environments and window managers they
  name (Awesome, bspwm, Budgie, Cinnamon, dwm, GNOME, Hyprland, i3, niri, KDE Plasma, Qtile,
  Sway, Ubuntu, Xfce), each belonging to its project, with a plain `default.svg`; they are
  shown only to name a session on the login screen.
- `faces/face-*.png` are WaveOS's own drawings, made by `faces/make_faces.py`.

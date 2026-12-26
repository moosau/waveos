// The part of the WaveOS desktop that Plasma still hosts, in its layout scripting: no panels
// at all. The menu bar and the Dock are WaveOS's own program, in shell/, and Plasma's own
// taskbar, or the Dock that was a panel of Plasma's before them, would be a second one.
panels().forEach(panel => panel.remove());

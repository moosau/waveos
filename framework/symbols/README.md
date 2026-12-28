# WaveOS's symbols

The line symbols the shell and the apps draw, one SVG each, named by what the program asks
for (`qrc:/symbols/wifi.svg` and the like). Every file is a 24 x 24 drawing in white on
nothing: programs fill it with their own colour through `SymbolIcon` or a similar mask, so
it is the drawing's shape, not its colour, that matters.

## Where they come from

Most are from [Lucide](https://lucide.dev) (version 1.96.0), used under the ISC licence;
the icons Lucide took from Feather are under the MIT licence. Both licences are in
`LICENSE-lucide.txt`, which must stay beside the files. Where a file here has another name
than Lucide's icon of the same meaning, it was made from the Lucide icon in the table:

| Here | Lucide | Here | Lucide |
|---|---|---|---|
| actions | layers | menu-highpower | gauge |
| audio-output | cast | menu-logout, person | circle-user-round |
| appearance, pane-appearance | contrast | menu-new, form | square-pen |
| apps, pane-apps | layout-grid | menu-open | folder-open |
| backward | rewind | menu-paste | clipboard-paste |
| calendar | calendar-days | menu-print, pane-printers | printer |
| chevron-forward-2 | chevrons-right | menu-quit | square-x |
| controls | layout-grid-circles | menu-recent | clock |
| desktop | app-window | menu-redo | redo-2 |
| display | sun | menu-rename | pencil |
| display-low | sun-dim | menu-restart | rotate-ccw |
| doc | file | menu-save | download |
| ethernet, pane-ethernet | ethernet-port | menu-selectall | box-select |
| files | folder | menu-services | cog |
| focus, sleep | moon | menu-settings, pane-general | settings |
| forward | fast-forward | menu-showall, menu-copy | copy |
| invert | square-split-vertical | menu-spelling | spell-check-2 |
| location | navigation | menu-substitutions | arrow-left-right |
| logout | log-out | menu-tabs | panel-top |
| magnifier | search | menu-undo | undo-2 |
| markup | pen-tool | menu-zoom | square-plus |
| markup-adjustcolor | sliders-horizontal | network, pane-network | globe |
| markup-adjustsize, menu-fullscreen | expand | nightshift | sunset |
| markup-instantalpha | wand-sparkles | overview | layout-dashboard |
| markup-note | sticky-note | pane-about, menu-about | laptop |
| markup-rectselect, menu-hide | square-dashed | pane-activity | square-activity |
| markup-shapes | shapes | pane-login-items | list |
| markup-shapestyle | align-left | pane-password | key-round |
| markup-sign | signature | pane-privacy | hand |
| markup-sketch | line-squiggle | pane-screentime | hourglass |
| markup-textbox | square-letter-a | pane-storage | hard-drive |
| markup-textselect | text-select | pane-wallpaper | flower |
| menu-close | x | photo | image |
| menu-cut | scissors | privacy-background | refresh-cw |
| menu-delete | trash-2 | privacy-camera | video |
| menu-duplicate | copy-plus | privacy-screen | monitor-dot |
| menu-forcequit | octagon-x | restart | rotate-cw |
| menu-help | circle-help | rotate-left | rotate-ccw-square |
| menu-hideothers | copy-minus | screenshot | scan |
| sidebar | panel-left | volume-high | volume-2 |
| volume-low | volume-1 | volume-muted | volume-x |
| weather | cloud-sun | | |

Every other file is Lucide's icon under the same name (wifi, lock, play, pause, plus,
power, share, check, the chevrons, and so on). `accessibility` and `pane-password` keep
Lucide's filled dots.

## WaveOS's own drawings

Drawn here in the same line style:

- `battery-0`, `battery-25`, `battery-50`, `battery-75`, `battery`: one outline with none,
  one, two, three or four bars filled;
- `pane-menubar`: two switches;
- `pane-trackpad`: a trackpad with its click bar;
- `screensaver`: a monitor with a moon inside;
- `zoom-actual`: a magnifier with a 1 in it.

To add one, draw it in the same 24 x 24 box, `fill="none" stroke="#fff" stroke-width="2"`
with round ends, and put it here under the name the program asks for.

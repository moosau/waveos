# WaveOS.Design

The design system WaveOS's own programs draw with: the WaveOS design kit in Figma
turned into tokens, and controls, containers and window chrome made only of those tokens.
One QML module, `WaveOS.Design`, installed into Qt's QML import path
(`/usr/lib/x86_64-linux-gnu/qt6/qml/WaveOS/Design`), so any program can import it without
linking to anything; and one C++ header, `<waveos/design/tokens.h>`, with every value for
code not written in QML (the Qt widget style).

```qml
import WaveOS.Design

PushButton { text: "Cancel" }
PushButton { text: "Save"; style: PushButton.Preferred }
PushButton { style: PushButton.Borderless; glyph: "chevronLeft" }     // WaveOS's Back
Switch { checked: true; controlSize: Design.Small }
CheckBox { text: "Show in menu bar"; tristate: true }

Rectangle { color: Tokens.colors.windowBackground; radius: Tokens.windowRadius }
```

It is built and installed by the `design` stage of the repository's `install.sh`, which
the `settings`, `shell` and `setup` stages bring in first when run on their own
(`build.sh`, then `install.sh <build dir>`, in this folder).

## What is here

| File | What it is |
|---|---|
| `tokens/build.py` | Writes the four generated files below from the decoded kit. |
| `Tokens.qml` | Generated. The singleton: palettes, metrics, type, shapes, effects, Liquid Wave, and how every control and container looks in each state. |
| `Palette.qml` | Generated. Every colour, for one appearance. |
| `Metrics.qml` | Generated. Every size-dependent measurement, for one control size. |
| `tokens.h` | Generated. Everything in Tokens.qml for C++, installed as `<waveos/design/tokens.h>`. |
| `src/Design.*` | The `Design` singleton: the system's dark/light and accent (from `framework/appearance`), and the `ControlSize` names. |
| `src/Glass.*` | `GlassBackdrop`, `GlassFace`, `GlassShadow`: KWin's blur behind the glass, its face and its shadow (see "The glass's blur"). |
| `*.qml` | The components (the table below), and the internal pieces they are made of. |
| `gallery/` | `waveos-design-gallery`: every component in every state, size and appearance. |

## WaveOS Liquid Glass (this copy)

This module keeps the WaveOS.Design API and every type name, but its palette, glass
tints/rims, corner radii and motion are retuned to WaveOS (see
`experiments/kit/qml/KitTokens.qml` and `docs/design-system.md`):

- **`Palette.qml`**: WaveOS light/dark surfaces (`#F5F5F7` / `#1C1D20`), text hierarchy
  (68% / 42%), control fills, hairline borders and frosted glass tints. `Design.accent`
  supplies the live accent from `~/.config/WaveOS/prefs.json`.
- **`src/Design.*`**: reads `themeMode`, `accentName`, `reducedMotion` and
  `reducedTransparency` from `~/.config/WaveOS/prefs.json` (followed live through a file
  watcher plus a 2s fallback poll; `auto` is dark 19:00–07:00). Falls back to KDE's
  `kdeglobals` through `Appearance` when that file is absent.
- **`Motion.qml`**: the single motion source — `instant` 100ms, `control` 180ms,
  `spatial` 260ms, `workspace` 320ms, all `OutCubic`/`OutQuart`, collapsing to 0 when
  `reducedMotion` is set. Controls animate state changes with it; there are no
  overshoot/spring/elastic curves in the design module.
- **`LiquidWave.qml` / `ControlGlass.qml` / `FieldBezel.qml`**: one choke point for glass
  materials: frosted WaveOS tints, crisp 1px light specular rim, hairline border, soft
  ambient shadow, and an opaque fallback under Reduce Transparency.

## How the tokens are made

Nothing in `Tokens.qml`, `Palette.qml`, `Metrics.qml` or `tokens.h` is typed by hand.
The kit (`kit.fig`) is decoded elsewhere into `tokens.json` (variables, text and effect
styles) and `components.json` (every component and variant, layer by layer); the decoded
files are not kept here. From them:

```sh
python3 -I framework/design/tokens/build.py path/to/tokens.json path/to/components.json
```

writes the four files, which are kept in the repository so building needs no kit. The
output depends only on the two inputs: running it twice gives the same bytes. Run it
again whenever the kit changes, and commit what it writes.

What it reads:

- **Colours**: every variable of the kit's Appearance collection, Light and Dark, named
  in camel case without the kit's notes in brackets (`Labels - Vibrant (Use Plus Lighter |
  Darker)/Primary` is `labelsVibrantPrimary`), typos mended (`Disabeld`).
- **Sizes**: the Sizes collection's five modes, Mini to XL (`globalHeight`,
  `buttonRadius`, `switchWidthTrack`, `popupInsetLeft`, `stepperWidth`, ...).
- **Type**: the text styles' sizes, weights, line heights and tracking. The family is
  left to the system's font, Inter (system/fixed-look sets it), and
  from 20 px Inter's display cut, `Tokens.displayFamily`. Inter is drawn at the weight
  and spacing that give the text styles their widths and ink, as measured:
  `INTERFACE_TRACKING` and `INTERFACE_WEIGHT` in `build.py`, which the text styles are
  written with and `Tokens.textWeight()` and `textSpacing()` give components drawing the
  kit's other fonts. `controlLabel` is the label of a push button, checkbox or radio button (the
  kit's Medium 13/16, drawn regular), which is not one of the named styles.
- **Effects**: the shadow styles, the background blur, the kit's Liquid Wave parameters
  and the three glass materials.
- **Shapes**: the window's, sheet's and group box's corners, the focus ring (from the
  kit's focused field), the switch's On/Off marks, and size-independent measurements of
  every control.
- **Looks**: for every variant of every component set read (Push Button, Switch,
  Checkboxes, Radio Button; Pop-Up Button to Color Well; Menu to Form), what it draws,
  keyed by the variant (`neutral.on.clicked.active`, `popUp.disabled`, `highlighted`).

### How a colour is read

There is one way, `bound_colour()` in `build.py`, used by every table:

- **A paint bound to a variable is the variable's colour** (Light and Dark as the palette
  has them) at the layer's opacity. The paint's hex is not read: Figma gives a bound
  colour's alpha a second time as the paint's opacity, and the decoded hex has the two
  multiplied (Labels/Primary, `#000000D9`, comes as `#000000B8` with an opacity of 0.85).
  Every bound paint in the kit that has an opacity has exactly its variable's alpha there,
  so nothing of the paint's own is lost. Unbound paints and fill styles have their opacity
  once, in the hex, and are read as they are.
- **Unbound colours** are the variable or fill style whose Light value they are (the tool
  tip's text is the kit's `Text - Vibrant/Primary` style), a variable's colour at an
  opacity of its own (the alert's red wash), black (a control's fill: `controlFill`) or
  white at an opacity, or one of `UNBOUND_COLOURS` (a list's selection blue is the accent;
  the traffic lights).
- **Vibrant greys have plain-alpha twins** in the containers (`labelsVibrantTertiaryAlpha`,
  ...): the kit's Labels - Vibrant and Fills - Vibrant are burnt in (Light) and added on
  (Dark); drawn plainly the dark ones vanish on glass. The twin is black at what the Light
  grey takes away and white at what the Dark grey adds.

### What the kit does not give

Where the kit gives nothing, or something wrong, the value comes from `WAVEOS_ADDITIONS`,
`SECOND_SET_ADDITIONS`, `UNBOUND_COLOURS` or `GLYPH_GEOMETRY` in `build.py`, each with its
reason, and is marked where it is written out:

- **Accent and destructive red in Dark.** The kit leaves `Controls/Tint` and
  `Controls/Destructive Red` opaque black in Dark: unfinished. WaveOS's own are used:
  the accent `#007AFF` and the destructive red `#FF4245`.
- **Colours the kit draws otherwise.** Where a kit colour is more than a level, or 1 % of
  alpha, away from the colour WaveOS draws, `MEASURED` has WaveOS's value: the
  tint in Light (`#007AFF`, not the kit's `#0D6FFF`), the quinary fill (1 %, not 2 %) and
  Dark's gray (`#98989D`).
- **Sizes and greys the kit has otherwise**, measured on WaveOS's own apps' windows at 2x,
  each written where it is overridden in `build.py`: a window's
  title (black at 70%, 13 points over a subtitle), a sidebar's names (90%), headings (50%, or
  25%: `sidebarLooks.faint`) and the hairline
  and the distance of a toolbar's grouped buttons and segments, a form row's gap after its
  icon, and the help button.
- **Controls in Dark.** The kit has no dark controls: their backing is a black layer at
  some opacity in both appearances. In Dark it is white at the same opacity (`controlFill`),
  the rule the kit's own `Fills - Opaque` colours follow. The black that darkens a coloured
  control while pressed stays black (`controlShade`). A dark field is white at 5%
  (`fieldFill`), the magnifying glass white.
- **The switch's marks** are `#C6C6C6` burnt in, in both appearances; in Dark, white at
  `0x41`, which is what Qt can do in place of the kit's `#414141` added on.
- **The dark window** is `#1E1E1E`, WaveOS's; the kit's window is white only. Menus,
  popovers, alerts and notifications are made of the Medium glass, which has a
  Dark mode; the popover's own fill takes the Medium glass's in Dark.
- **The traffic lights' hover marks**, an inactive sidebar item, a mixed menu item: the
  kit draws none; WaveOS's are in `WINDOW_CONTROL_MARK` and `SIDEBAR_INACTIVE_SYMBOL`.
- **Symbols**: the kit draws them as a symbol font WaveOS does not use. `GLYPH_GEOMETRY` says how Glyph draws each symbol the kit
  uses (Tokens.glyphGeometry, and in tokens.h), matched to the kit's renders.
- **Motion**: the kit has none. The switch's knob takes WaveOS's spring; the indeterminate
  bar and circle WaveOS's speeds.

The accent the user chose in Settings → Appearance (read by `Design.accent`) replaces the
kit's tint wherever it fills (`Palette.accent`) and the kit's blue wherever it colours text
or a glyph (`Palette.accentLabel`). Until one is chosen they are `#007AFF` and the
kit's `#0088FF`.

## Using it

### Appearance, size and window

- **`dark: Tokens.dark`**: every component has a `dark` property, the system's appearance
  (`Design.dark`) unless set, so one component, or a part of a window, can be drawn for the
  other appearance. `Tokens.colors` is the palette for `Tokens.dark`; `Tokens.lightColors`
  and `Tokens.darkColors` are both always there. Setting `Tokens.dark` changes the whole
  program.
- **`controlSize: Design.Medium`**: one of `Design.Mini`, `Small`, `Medium`, `Large`,
  `XL`, where the kit has sizes. All measurements come from `Tokens.metrics(controlSize)`.
- **`windowActive: Tokens.alwaysActive || Window.active`**: drawn grey when its window is
  not the one in use, as the kit's "Active Window = False" variants are. A program whose
  windows are always the one in use (a full-screen surface: the setup assistant, the lock
  screen, the shell's panels) sets `Tokens.alwaysActive = true` once, and every component
  is drawn active; one component can still set `windowActive` itself.
- **`focusRingVisible: visualFocus`** (fields: `activeFocus`): the kit's focus ring when
  the keyboard brought the focus. Settable, so the gallery can show it.

### Conventions every component follows

- **Built on `QtQuick.Templates`** (`T.Button`, `T.Switch`, `T.Popup`, `T.Menu`, ...), so
  behaviour, keyboard handling and accessibility are Qt's. Use Qt's own properties and
  signals for what Qt has: `text`, `icon.source`, `checked`, `checkState`, `enabled`,
  `down`, `model`, `currentIndex`, `clicked()`, `toggled()`, `open()`.
- **The look is the kit's variant.** A component works out its key from its state and
  reads everything it draws from its table in Tokens: idle, clicked (`down`), disabled
  (`!enabled`), and the kit's other states where it has them. There is no hover look where
  the kit has none.
- **Colours are never written in a component**: a look names a colour of the palette
  (`colors[look.label]`, or `[name, opacity]` in the containers' tables), or the component
  uses one by name (`colors.accent`).
- Everything used must exist in Qt 6.10 (the version WaveOS ships); a property that does not
  stops the program that loads the module.

### Components

Kit names are the component sets read (`/` is a page or a variant set inside one).

**Controls**

| Component | Kit | API (besides Qt's and the conventions above) |
|---|---|---|
| `PushButton` | Push Button | `style`: `PushButton.Neutral` (default), `Colored`, `Secondary`, `Destructive`, `Preferred` (the default button), `Borderless`, `BorderlessBezel` (borderless until checked); `checkable` for the kit's "On" variants; `glyph` (a Glyph name before the text, or alone: `"chevronLeft"` on a Borderless button is Back) or `icon.source` (any image, in the label's colour; `icon.width`/`height`); `display` (Qt's: `IconOnly`, `TextOnly`). |
| `Switch` | Switch, _Knob | `mixed`; `showsStateMarks` (the kit's "Show AX Label"). `text` is for assistive technology only. The knob can be dragged. |
| `CheckBox` | Checkboxes | `tristate`, `checkState`. |
| `RadioButton` | Radio Button | `mixed`. Exclusive with its siblings (`autoExclusive`). |
| `PopUpButton` | Pop-Up Button, Window/Pop-Up Button, Pop-Up with Menu | ComboBox's (`model`, `currentIndex`, `textRole`); `menu` (a `Menu` opens over it, its chosen item on the label; any other Popup opens under it); `toolbar` for the toolbar's (the kit's Medium to Medium, its XL for Large and XL); `form` for the borderless one in a form's row (`Tokens.popUpFormLooks`: the value, then the chevron on a 20-point disc). |
| `PullDownButton` | Pulldown Button, Window/Pull Down Button, Pulldown with Menu | Button's; `menu` opens on click; `toolbar` (shows `icon.source` where the kit has a symbol). |
| `ComboBox` | Combo Box | ComboBox's, editable; `menu`; `indicatorPressed`. |
| `TextField` | Text Field, _Input Fields | TextField's; `placeholderText`. |
| `SearchField` | Search Field, _Search Fields, _Clear, Window/Search | TextField's; the clear button and `cleared()`, in the toolbar too; `toolbar` (24 high to Medium, 36 for Large and XL). |
| `Stepper` | Stepper/No Field, Inside Field, Outside Field, _Form Stepper | SpinBox's; `style`: `Stepper.NoField`, `InsideField` (default), `OutsideField`, `Form`; `upPressed`, `downPressed`. |
| `SegmentedControl` | Segmented Control, Window/Segmented Control, Multi-selection | `model` (labels, or objects: `text` with `bold`/`italic`/`underline`, or `symbol`, an image drawn as SymbolIcon in the label's colour), `symbolSize`, `currentIndex` (-1 for none), `multiSelection` and `selection`, `activated(index)`; `toolbar` (24 high to Medium, 36 for Large and XL; a hairline between two segments neither of which is chosen). |
| `Slider`, `CenterBiasedSlider` | Slider, Slider - Center-biased, _Knob, _Track Filled/Unfilled | Slider's; `tickMarks` (the kit draws 11), `centerBiased`, `held`. Horizontal. |
| `Dial` | Dial (Circular Slider) | Dial's; `held`. |
| `ProgressBar` | Determinate, Indeterminate | ProgressBar's; Small thickness for Mini and Small, Medium otherwise. |
| `ProgressCircle` | Progress Circular | ProgressBar's; small for Mini and Small; indeterminate turns. |
| `ScrollBar` | Scrollbar - Vertical/Horizontal | ScrollBar's; overlay: shows while active or hovered. |
| `DisclosureButton` | Disclosure Button | checkable: `checked` is "Disclosed". |
| `DisclosureTriangle` | _Disclosure - Folder, _Disclosure - Header, _Chevron | checkable: `checked` is open; `style`: `DisclosureTriangle.Folder`, `Header`, `Chevron`. |
| `HelpButton` | Help Button (internal) | Button's. WaveOS's: 24 across, a push button's grey. |
| `ColorWell` | Color Well | `color`; checkable: `checked` is "Color Selected". |

**Containers and window chrome**

| Component | Kit | API |
|---|---|---|
| `LiquidWave` | Materials / Liquid Wave - Large, Medium, Small | `size`: `LiquidWave.Large`, `Medium` (default), `Small`; `primary` (the small glass tinted with the accent); `radius`, `shadows`, `blur`, `maskInput`, `saturation`/`contrast`/`intensity`; `blurred` (read-only: KWin is blurring behind it). |
| `Menu` | Menu | Qt's Menu (popup, Actions, submenus, keys); `hasCheckColumn` and `hasSymbolColumn` (on when any item is checkable / has `icon.source`); `controlSize` and `dark` pass to its rows. |
| `MenuItem` | _Menu Item, _Shortcuts | Qt's MenuItem: `text`, `icon.source`, `checkable`/`checked`, `enabled`, `highlighted`; `mixed`; `shortcut` ("⇧⌘Z", a cell a key); `hasSubmenu`/`submenuOpen` for a row drawn outside a menu. |
| `MenuHeader`, `MenuSeparator`, `MenuBackground` | Header, Separator, _Menu BG | `text`; none; a LiquidWave with the menu's corners and shadows. |
| `Popover` | Popover (12 directions) | Qt's Popup; `arrowDirection`: `Popover.NorthLeft` ... `WestBottom`; `target` (it places itself with the arrow on the target's edge). |
| `ToolTip` | Tooltip | Qt's ToolTip, as a child (`visible: hovered`). |
| `Alert` | Alert, _Buttons | modal Popup; `title`, `message`, `iconSource` / `iconName` (default: the program's own icon, `AppIcon`; `showsIcon: false` for none), `buttons` (labels), `defaultButton`, `destructiveButton`, `layout` (`Automatic`, `Stacked`, `SideBySide`), `showsSuppression`/`suppressionText`/`suppressed`; `buttonClicked(index)`. |
| `Sheet` | Sheet, Dialogs / Overlay, Small | modal Popup in the middle of its parent, dimming it; the kit's dialog padding (`Tokens.sheetLooks`); `persistent` (Escape and clicks outside do not close it; only `close()`). |
| `Notification` | Notification | a button: `icon.source`, `title`, `text`, `time`, `imageSource`. |
| `WindowControls` | Window Controls / Standard, Utility | `style`: `Standard`, `Utility`; `windowActive`; `acts` (close, minimise, zoom its window); `minimizable`, `zoomable`; `showsMarks`; `closeClicked()`, `minimizeClicked()`, `zoomClicked()`. |
| `TitleBar`, `WindowTitle` | Standard Window / Title Bar, Window Title / Standard | `title`, `subtitle`, `symbolSource` (the title 15, or 13 over a subtitle); TitleBar: `showsControls`, content after the title; dragging moves the window, a double click zooms it. |
| `WindowMover` | (the title bar's empty room) | none: fill a bar of your own chrome with it, under its buttons; dragging moves the window (`startSystemMove`), a double click maximises or restores it. |
| `Toolbar` | the examples' toolbar | `title`, `subtitle`; content at the start, `trailing` at the end; moves and zooms the window as a title bar does. |
| `ToolbarButton`, `ToolbarGroup` | Window / Button, Window / Button Group, _Buttons / Medium, XL | ToolButton's (`icon.source`, `checkable`); the kit's Medium for Mini to Medium, its XL for Large and XL; in a group, no glass of its own and a pill when checked. ToolbarGroup: `divided`, a hairline between buttons; 36 apart at Large. |
| `UtilityPanel` | Utility Panel, Utility Panel / Title Bar | `title`, `windowActive`, content below its bar. |
| `SidebarPanel` | Sidebars / Example | Full-height pane flush to the window edge. Set `showsControls` when the pane owns the traffic lights. |
| `WindowBackground` | (the window under a sidebar) | the window's colour, with a hole where a `sidebar`'s glass is, so the desktop shows only through the glass. |
| `SidebarItem` | Sidebars / Item, Folder | ItemDelegate's: `text`, `icon.source`, `highlighted` (selected), `enabled`; `detail`, `iconIsSymbol`, `expandable`/`expanded`, `level`, `windowActive`; Small, Medium, Large. |
| `SidebarSectionHeader` | Section Header | `text`, `detail`, `expanded`, `showsDisclosure`; `faint`, the paler heading of Notes, Reminders and Passwords. |
| `SidebarDisclosure` | _Disclosure - Folder, Header | a DisclosureTriangle sized for a sidebar's rows: `kind` (`SidebarDisclosure.Folder`, `Header`), `expanded` (its `checked`), `controlSize`, `toggles`; `sidebarLook`. |
| `ListItem` | List Item / Primary Column, Secondary Column | ItemDelegate's; `columns`/`columnWidths`, `alternate`, `expandable`/`expanded`, `level`, `windowActive` (selected, inactive). |
| `ColumnHeader`, `GroupTitle` | Column Header, Group Title | `text`, `first`, `sorted`, `sortOrder`; a Text. |
| `GroupBox` | Group Box | Qt's GroupBox: `title`. |
| `FormSection`, `FormRow` | the Form example's Form Group and Row | `title`; FormRow: `title`, `subtitle`, `subtitleWraps` (on: a long subtitle wraps; off: it ends in an ellipsis), `iconSource`/`iconColorName`/`iconSize`, its control as its child, `below` (content under the title). |
| `LeadingAccessory`, `TrailingAccessory`, `AccessoryIcon` | Leading Accessories, Trailing Accessories, _Left Accessory Icons | `title`, `subtitle`, `subtitleWraps`, `availableWidth` (the room the texts are kept within; FormRow sets it), icon, `checkable`, `disclosable`; `text` and `kind` (`Label`, `Disclosure`, `Info`, `More`); `size` (`Small` 20, `Large` 26), `source`, `colorName`. |

**Building blocks**, for programs that draw controls or chrome of their own

| Component | API |
|---|---|
| `Glyph` | The kit's symbols drawn as strokes, at the type size and weight the kit sets them in. `name` (also `kind`): `chevronLeft`, `chevronRight`, `chevronUp`, `chevronDown`, `chevronUpDown`, `magnifier`, `clear`, `help`, `check`, `dash`, `close`, `minimize`, `zoom`, `info`, `more`; `size`, `weight`, `color`, `knockout` (what shows through the clear button's cross). The chevrons are as big as their ink; the marks fill the item's square. |
| `SymbolIcon` | Any image in one colour, at any size, where the kit names a symbol: `source`, `color`, `size` (its square, unless given a width and height). (Not `Symbol`, which would hide JavaScript's.) |
| `FocusRing` | The kit's focus ring round a shape: fill it to the shape; `radius`, `color` (the accent). |
| `KitShadow` | A solid surface's shadow as Tokens lists one: `shadows`, `radius`. Inner shadows are left out. |

**Put together from the kit's parts**, for what several apps have. They were copied from app to
app before; an app that has one of its own now fails `scripts/design-check.py`, and with it
the release.

| Component | API |
|---|---|
| `GlassButton` | A button of glass over a window's content: `style` (`Glass`; `Plain`, on glass it shares; `Flat`, on a sidebar), and `symbol` (a picture), `glyph` (one of Glyph's) or `text`; `tint`, `symbolSize`, `glyphSize`, `glyphWeight` (thin, as WaveOS draws them, unless set). Flat, it is a capsule while held or `checked`. |
| `SidebarItem`'s variants | Beyond the kit's: `leading` (a component before the name: Calendar's checkbox, Reminders' disc), `leadCentre`, `labelInset` and `pillHeight` (an app's own places; the pill fills the row unless set), `faintSelection` (the fainter pill of the Store, Calendar, Contacts, Notes and Reminders), `detailBadge`, `trailingSymbol`; `picked()` on the press, `menuWanted(item)` on the other button's. |
| `ResizeEdges` | The edges and corners a frameless window is resized by: `thickness`, `sides`. |
| `ChoiceButton` | A PopUpButton with its menu made from `model`: `currentIndex`, `activated(index)`. |
| `DateField` | A date or a time to type, written in the computer's order ("Sep 12, 2025", "12 Sep 2025") and read in any: `value`, `time`, `edited(value)`. |

### Changing the design

- A colour, a size or a look: `tokens/build.py`, then run it. Every app has it once built.
- How a part looks or behaves: its `.qml` here.
- A part an app needs that is not here, or not quite: give the part here a variant. An app
  keeps its own layout (`Look.qml`: where things are in its window) and nothing else.

Internal (not importable): `Bezel` (a control's backing layers), `FieldBezel` (a field's
backing), `ControlGlass` (a LiquidWave Small with the toolbar controls' pressed fill),
`AlertButton`.

A settings form:

```qml
Column {
    padding: Tokens.formLooks.contentPadding[0]
    spacing: Tokens.formLooks.sectionSpacing
    FormSection {
        width: parent.width - 2 * parent.padding
        title: "Appearance"
        FormRow { title: "Show in menu bar"; Switch { checked: true } }
        FormRow { title: "Icon size"; TrailingAccessory { text: "Large"; kind: TrailingAccessory.Disclosure } }
    }
}
```

### Adding a component

1. In `tokens/build.py`, read the kit's component set into a looks table: one entry per
   variant, keyed by its variant properties, naming palette colours (through
   `bound_colour()`, `paint()`, `Inks` or `KitColours`, never a paint's hex for a bound
   colour) and opacities; add it to `second_set_controls()` or `container_looks()`, which
   write it into Tokens.qml and tokens.h. Run it.
2. Write `<Name>.qml` on the matching `T.*` type with the conventions above, drawing only
   from `Tokens`, its palette and its metrics, and from the pieces here (`Bezel`,
   `FocusRing`, `Glyph`, `SymbolIcon`, `LiquidWave`, `KitShadow`).
3. Add it to `QML_FILES` in `CMakeLists.txt` (and to `QT_QML_INTERNAL_TYPE` only if no
   program should use it on its own).
4. Give it rows in the gallery for every variant the kit has, light and dark, and set the
   screenshot beside the kit's picture of it.
5. Add it to the tables above.

## C++: tokens.h

`<waveos/design/tokens.h>` (namespace `WaveOS::Design`, C++20) has everything Tokens.qml has:

- every colour as a `ColorPair` (`labelsPrimary.light`, or `labelsPrimary(dark)`), QRgb
  `0xAARRGGBB`;
- every size-dependent measurement as `std::array<double, 5>`, indexed by `ControlSize`
  (`globalHeight[sizeIndex(ControlSize::Medium)]`);
- type (`TextStyle`), shapes and the focus ring, shadows (`Shadow`), blur, motion;
- the first controls' looks as `ControlLook` arrays (`pushButtonLooks`, ...);
- the second set's and the containers' tables, each a namespace (`menuLooks::separator`,
  `fieldLooks::idle::ringOpacity`, `listLooks::selectedInactive::fill`), a key with dots
  written with underscores (`popUpButtonLooks::popUp_clicked`). A colour there is a
  `const ColorPair *`, or a `Tint` (colour and opacity; `tint(dark)` gives the QRgb); a
  font a `TextStyle`; padding `std::array<double, 4>` (top, right, bottom, left);
- `glyphGeometry`: how Glyph draws each symbol, for C++ that draws the same.

`controlsTint` is where the accent goes, `accentsBlue` where the accent colours text.

### Switching the Qt widget style to it

`distribution/patches/breeze/controls.patch` has its own `kstyle/breezewaveos.h` with the kit's numbers
typed in. Each of its constants and where tokens.h has it (`[M]` is `[sizeIndex(Medium)]`;
the Mini and Small rows of its `ControlSize` structs are the same arrays at `Mini`,
`Small`):

| breezewaveos.h | tokens.h |
|---|---|
| `Medium.height`, `.radius`, `.buttonPadding` | `globalHeight[M]`, `buttonRadius[M]` (or `globalRadius`), `buttonPaddingHorizontal[M]` |
| `.checkbox`, `.checkboxRadius`, `.radioDot` | `checkboxesWidth[M]`, `checkboxesRadius[M]`, `radioButtonWidthDot[M]` |
| `.popupInset`, `.comboButtonWidth`, `.comboButtonRadius` | `popupInsetLeft[M]`, `comboButtonWidthButton[M]`, `comboButtonRadiusButton[M]` |
| `.stepperWidth`, `.stepperSeparator` | `stepperWidth[M]`, `stepperWidthSeparator[M]` |
| `.segmentMargin`, `.segmentSeparator` | `segmentedControlMargins[M]`, `segmentedControlHeightSeparator[M]` |
| `.knobWidth`, `.knobHeight` | `sliderKnobWidth[M]`, `sliderKnobHeight[M]` |
| `.fieldInsetLeft`, `.fieldInsetRight` | `fieldsInsetLeft[M]`, `fieldsInsetRight[M]` |
| `ButtonCapsuleHeight` (28) | `globalHeight[Large]` (`buttonRadius` is 1000 from Large up) |
| `FillIdle`, `FillClicked` | `pushButtonLooks` `neutral.off.idle.active` / `.clicked.` bezel (`Layer::Fill`, 0.05 / 0.15) |
| `FillCheckedIdle`, `FillCheckedClicked` | `neutral.on.idle.active` / `neutral.on.clicked.active` (0.13 / 0.2) |
| `FillOnClicked` | `checkBoxLooks` `on.clicked.active` |
| `DisabledOpacity` | any disabled look's `bezelOpacity` (0.5) |
| `AccentClickedShade` | a clicked coloured look's second layer (`Layer::Shade`, 0.15) |
| `FieldBorder`, `FieldBorderDisabled` | `fieldLooks::idle::ringOpacity`, `fieldLooks::disabled::ringOpacity` (`ring` is `controlFill`) |
| `FieldDarkLift` | `fieldFill.dark` (white at 5%) |
| `FocusRingThick`, `...ThickAlpha`, `FocusRingThin`, `...ThinAlpha` | `focusRingWidth`, `focusRingOpacity`, `focusRingInnerWidth`, `focusRingInnerOpacity` |
| `SearchTextInset`, `SearchGlyphSize` | `searchFieldLooks::idle::textX`, `fieldsFontSizeSearchGlyph[M]` (the glyph's box: `searchGlyphWidth`) |
| `PopupChevronGap`, `PopupChevron*` | `popUpLabelSpacing`; the chevrons: `glyphGeometry::box::chevronUpDown`, `upDownArm`, `stroke` at `popupFontSizeChevron[M]` |
| `ComboButtonInset` | `comboButtonInset[M]` |
| `StepperGap`, `StepperSeparator`, `StepperChevron*` | `stepperFieldSpacing`, `stepperLooks::<state>::separator`/`separatorOpacity`, `glyphGeometry::box::chevronUp` at `stepperFontSize[M]` |
| `CheckmarkPen`, `DashWidth`, `DashHeight` | `checkboxesWidthCheckmark[M]`/`checkboxesHeightCheckmark[M]` (and `glyphGeometry::markLines::check`), `radioButtonWidthDash[M]`, `radioButtonHeightDash[M]` |
| `ToggleLabelSpacing` | `radioButtonSpacing[M]` |
| `TrackThickness`, `TickSize`, `TickAlpha` | `sliderTrackFrame` less the insets (`sliderTrackInsetVertical[M]`), `sliderTickSize`, `sliderLooks::ticks_*::tickOpacity` |
| `KnobShadow*` | `sliderLooks::knob_default_idle::knobShadow` (same as `switchKnobShadow`) |
| `KnobDarkGrey` | none (WaveOS's); `knob_default_idle::knobFill` is the kit's |
| `ProgressMedium`, `ProgressSmall` | `progressBarHeightMedium`, `progressBarHeightSmall` |
| `ScrollLane`, `ScrollThumb`, `ScrollInset`, `ScrollThumbFill` | `scrollBarWidth`, `scrollBarThumbWidth`, `scrollBarInset`, `scrollBarLook::thumbOpacity`; `ScrollThumbHover`, `ScrollThumbHeld` are WaveOS's |
| `SegmentSeparator` | `segmentedControl::separator` (`labelsVibrantQuaternary`) |
| `GroupBoxRadius`, `GroupBoxFill` | `groupBoxRadius`, `formLooks` group fill (`fillsOpaqueQuaternary`) |
| `MenuSeparator` | `menuLooks::separator`; the rest of the menu: `menuLooks::*`, `menuHeight[M]`, `menuInset*[M]` |
| `TooltipRadius`, `TooltipShadowAlpha`, `TooltipMargin*` | `toolTipLooks::radius`, `toolTipLooks::shadow`, `toolTipLooks::padding` (3, 6, 2, 6) |
| `HeaderHeight`, `HeaderLine`, `HeaderSeparator`, `HeaderLabelInset`, `HeaderArrowInset` | `listLooks::columnHeader::first_plain::height`, `::border`, `::padding`/`labelPadding`, `sortWidth` |
| `SelectionRadius`, `SelectionInset`, `SelectionInactive`, `SidebarSelection` | `listLooks::row::radius`, `listLooks::row::inset`, `listLooks::selectedInactive::fill`, `sidebarLooks::medium_symbol_selected::fill` |
| `Glass*` | `liquidGlassLooks::small::fill` (`glassSmall`), `::specular` (the rim), `::shadow` |
| `GlassPressed` | `toolbarButtonLooks::<kind>_clicked::pressed`/`pressedOpacity` |
| `ToolBarItemSpacing` | `windowLooks::toolbar::spacing` |

Where breezewaveos.h's dark strengths differ (it takes the kit's dark Fills steps, 0.10 for
0.05), tokens.h follows the rule above (white at the Light strength); that is the one
choice to make when switching.

## The gallery

```sh
waveos-design-gallery --page buttons     # Push Button: every style, state, window state, size
waveos-design-gallery --page toggles     # Switch, Checkbox, Radio Button
waveos-design-gallery --page controls    # or one part: controls-popups, -fields, -steppers,
                                      # -segmented, -sliders, -progress, -disclosure
waveos-design-gallery --page containers  # or one part: containers-glass, -menus, -popovers,
                                      # -alerts, -windows, -sidebars, -lists
waveos-design-gallery --page form        # a window with a sidebar and a settings form
waveos-design-gallery --page toggles --scale 2   # at 2x, as the kit's pictures are
```

From the build tree it finds the module beside itself (`<build>/qml`). The light half
sits on the kit's canvas colour (`#F5F5F5`), so it can be laid beside the kit's pictures;
the dark half on WaveOS's dark window.

## The glass's blur

`src/Glass.*` are the shell's `GlassBackdrop`, `GlassFace` and `GlassShadow`
(`desktop/shell/src/Glass.*`), moved here with the same QML names and properties: GlassBackdrop
asks KWin (KWindowEffects) to blur behind its rounded shape and to strengthen what is
behind; GlassShadow casts a shadow that stops at the glass's edge. Their C++ class names
here are their own (`DesignGlassBackdrop`, ...), so a program with both copies has two
separate sets; two sets must not both put glass in one window. The shell switches to
these by removing `src/Glass.cpp` and `src/Glass.h` from its `CMakeLists.txt` and adding
`import WaveOS.Design` to `qml/Glass.qml`, which uses only those three types and their
properties; `Look.qml`'s figures stay its own. Where a shell file has a type of the same
name as one here (its `Alert.qml`), it should import the module qualified
(`import WaveOS.Design as D`).

## What the kit has that is not reproduced

- **Blend modes.** The kit burns labels and backings into what is under them (Linear
  Burn) and lights glyphs over glass (Plus Lighter); its pressed toolbar control lays its
  vibrant fill under the glass with Linear Burn. Qt Quick draws with plain alpha; on an
  opaque window the difference is a level or two, on glass more (hence the containers'
  plain-alpha twins). Fills burnt in or dodged (Color Dodge, Linear Burn, Screen) are left
  out of the glass.
- **Refraction, dispersion and splay** of the glass effect: no window manager WaveOS runs on
  can bend what is behind. LiquidWave draws the blur (KWin's), the plain fills, the
  specular rim (white at the kit's specular intensity at the light angle's corners, half
  that between) and the shadow; the raw parameters are kept in `liquidGlassEffects` and
  `liquidGlassMaterials`.
- **Continuous corners.** The kit's corners are smoothed (Figma's corner smoothing 0.6, the
  squircle); Qt's rounded rectangles are circular arcs.
- **Inner shadows.** The held switch knob is clear glass lit by white inner shadows
  (drawn as a white line just inside its edge); the progress circle's ring and the
  accessory icons' bevel are not drawn.
- **Other fonts and symbol sets** are not used: Glyph draws the symbols, SymbolIcon takes the
  program's image.
- **Increased contrast.** The kit's `Colors` collection has IC modes for two colours only;
  they are not read.
- **Placement the kit does not give**: a popover's content brings its own margins, a tool
  tip sits under its control, a sheet in the middle of its parent. The form's group in the
  kit's example has no title; FormSection's is in the kit's Group Title type.
- The kit's legacy internal components (_Combo Box Button, Segmented Control -
  Multi-selection's blue, Search Field [internal]) are not used, the current ones are; the
  kit's text field keeps its text Primary when disabled (only the fill fades), and so does
  this; the kit has no indeterminate circle and no vertical slider.

## Sidebar and motion contract

Use `SidebarPanel` for the surface. Use `WindowMetrics.radiusFor(window)` for the frame. The fill, background cutout and compositor blur share the same left radii, including square maximized and full-screen states. Keep the content seam square and omit any inset or shadow. Use `SidebarItem` for neutral selections. Settings requests `accentSelection` for active navigation. Inactive selections use neutral ink in both variants. A custom backdrop can supply `backdropTint` and `backdropBorder` to avoid a second glass layer. Use `SidebarToggle` for a collapsible sidebar. The window owns visibility and the shortcut. Bind `shown` to that same state and handle `onToggleRequested`. Use the flat style over an existing panel. A separate chevron can open additional options. Fixed navigation panels do not need a disclosure button.

```qml
SidebarToggle {
    shown: window.sidebarShown
    style: shown ? GlassButton.Flat : GlassButton.Glass
    onToggleRequested: window.sidebarShown = !window.sidebarShown
}
```

Use `Motion.instant` for hover, `Motion.control` for everyday transitions and `Motion.spatial` for larger movement. Bind easing to Motion. Stop repeating animations when `Motion.reduced` is true. Keep time-based simulation and playback separate from UI transitions. Run `python scripts/design-check.py` before submitting a new control.

## Window layout and interaction

Use `WindowMetrics` for toolbar geometry, control insets, text sizes and sidebar offsets. Bind the sidebar to `sidebarWidth(preferred, available, minimumContent)` when space is limited. The toggle follows layout mirroring. Use `Design.accentChoices()` and the swatches defined in [Accents.h](../appearance/Accents.h) for appearance pickers.

Prefer a named kit control. For a custom card with a single action, place an `ActionArea` inside the visual item. It fills its parent, supplies keyboard activation and paints a focus ring. Give it a localized label and keep sibling buttons above the hit area. Use gesture handlers for drag and selection.

```qml
ActionArea {
    label: qsTr("Show details")
    onClicked: window.showDetails()
}
```

The Accessibility Display switch sets `kdeglobals` group `WaveOS`, key `IncreaseContrast`. Bind to the palette for text, dividers, border colors and filled selections. Use `Design.reducedTransparency` for material decisions. Contrast mode makes the sidebar opaque without overwriting the user's transparency preference.

Preferences in `WaveOS/prefs.json` override appearance defaults per valid key. An explicit KDE `AnimationDurationFactor` controls reduced motion, with zero disabling motion. Without that key the JSON `reducedMotion` value applies. Read motion through the shared design API so a stale preference cannot override a system accessibility setting.

Run `sh tools/build/test-design.sh build/desktop/components` from the repository root to exercise the compiled controls and motion preferences.

Use `SidebarResizeHandle` for an adjustable sidebar. Set `edge` to its visible right edge, `currentWidth` to the fitted width, and `minimum` and `maximum` to the window's supported bounds. Persist changes in `onResizeRequested`. The handle supports dragging, arrow keys and accessibility actions. The window owns its width preference so resizing a narrow window need not overwrite a wider saved layout.

For text, use the style matching its role. For example, use `Tokens.calloutRegular.pixelSize` for callouts. Match warning and error colors to the active palette. Keep document ink and illustration colors independent of the chrome.

# WaveOS Design System

WaveOS's interface is built from one design module, **`WaveOS.Design`** (`framework/design`),
and one optional GPU showcase/library, **`WaveOS.Kit`** (`experiments/kit`). Every
first-party app and the shell draw their controls, type, surfaces and motion from them.

## Tokens and motion

- `framework/design/Tokens.qml` and `Palette.qml` hold colour, type, spacing, radii, elevation
  and glass tokens for Light and Dark.
- `framework/design/Metrics.qml` holds the layout measures shared by the shell and apps.
- `framework/design/Motion.qml` is the single source for durations and curves used by the
  revamped shell and app transitions: instant 100 ms, control 180 ms, spatial 260 ms,
  workspace 320 ms, all decelerating (OutCubic/OutQuart) with no overshoot; Reduce Motion
  collapses them to 0 ms.
- `experiments/prefs` also exposes the same preferences through
  `~/.config/WaveOS/prefs.json`: theme (light/dark/auto), accent, reducedMotion and
  reducedTransparency. WaveOS.Design, the fallback shell, the compact settings app and the
  appearance bridge in `framework/appearance/Appearance.cpp` all read and write this file, so
  a change applies everywhere at once.

## GPU Liquid Glass

All glass surfaces in `WaveOS.Design` render with GPU fragment shaders:

- `framework/design/shaders/liquid_glass.frag` is the canonical optical model: a
  superellipse-blended squircle SDF, anti-aliased coverage, live-backdrop mode with
  12-tap golden-angle frosted blur, curved-bevel refraction, chromatic dispersion, frost
  haze and micro-grain, vibrancy adjustment, directional specular rim and inner shadow;
  and overlay mode with authored fill, top sheen, directional rim colours, inner rim band,
  inner shadow/glow and hairline.
- `framework/design/GlassShaderFace.qml` maps WaveOS.Design's `GlassShaderFace` API onto the
  shader. It replaces the old QPainter face at every glass call site — `LiquidWave.qml`
  (panels, popups, alerts, sidebars, toolbars and notifications), the shell's `Glass.qml`,
  `WidgetPlate.qml` and the Dock plate — so every frosted panel in the desktop is drawn on
  the GPU. `GlassBackdrop` still asks KWin to blur the wallpaper behind each window, and
  `GlassShadow` draws the soft drop shadows around glass.
- The C++ `GlassFace` property API is preserved: radius, outset, fill, sheen, sheenReach,
  rimWidth, rimBright/rimDim, rimOneSided, innerWidth, innerBright/innerDim, hairline,
  innerShadow/innerShadowDepth, innerGlow/innerGlowDepth.
- Where a live in-window backdrop is supplied, the same fragment shader can capture it
  with a `ShaderEffectSource` and run the frosted-refraction path (`backdropSource`).

`experiments/kit` (`WaveOS.Kit`) is the standalone GPU design kit used by the fallback
shell, the compact settings app and the gallery. Its `GlassSurface.qml` renders G2-continuous
squircles with live backdrop capture, multi-tier materials (`clear`, `floating`, `sidebar`,
`control`, `solid`) and accessibility fallbacks; `KitTokens.qml` holds its tokens;
`glass_shadow.frag` draws analytical SDF drop and contact shadows. The bundled
`experiments/gallery` app (`waveos-gallery`) shows and tunes every optical parameter live.

## Shared components

- `framework/design/`: `LiquidWave`, `Menu`, `MenuItem`, `Popover`, `Alert`, `Sheet`,
  `Notification`, `SidebarPanel`, `Toolbar`, `WindowControls`, buttons, switches, sliders,
  fields, segmented controls, progress indicators, scroll bars and the rest of the WaveOS
  control set.
- `experiments/kit/qml/`: `GlassSurface`, `Button`, `Toggle`, `Slider`, `SearchField`,
  `SidebarItem`, `FloatingSidebar`, `CapsuleToolbar`, `GroupedCard`, `TrafficLights`, `Icon`.

## Shells

- **WaveOS Shell** (`desktop/shell/`): the primary session shell — Menu Bar, Dock (WaveOS's own
  `Dock.qml`, its icon kit and defaults), Control Center, Search, Notification Center,
  widgets, screenshots and screen saver.
- **WaveOS fallback shell** (`experiments/fallback-shell`, binary
  `waveos-fallback-shell`): a self-contained layer-shell desktop for lightweight installs
  and development. It implements the Menu Bar, Dock, Control Center, Notification Center,
  Search, Overview, app launcher, dialogs and toasts using `WaveOS.Kit`, and can
  run with `--wallpaper-only` to paint the Golden Gate wallpaper layer behind WaveOS Shell.

## Credits

The Golden Gate wallpaper, fallback shell icons and third-party notices are documented in
`NOTICE` and `experiments/fallback-shell/assets/CREDITS.md`.

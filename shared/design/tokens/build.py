#!/usr/bin/env python3
"""Writes the design system's tokens from the WaveOS design kit in Figma, so that no colour or
measurement of it is typed by hand.

The kit is decoded elsewhere into two files, which this reads:

  tokens.json      the kit's variables (colours in Light and Dark, the five control
                   sizes), its text and effect styles
  components.json  every component and variant, layer by layer

and from them writes, next to this folder:

  Palette.qml   every colour, one instance per appearance
  Metrics.qml   every size-dependent measurement, one instance per control size
  Tokens.qml    the singleton apps use: the palettes, the metrics, text styles, effects,
                radii, and how each control looks in each of its states
  tokens.h      the same values for C++, for the Qt widget style and anything else
                not written in QML

The control looks are taken from the kit's own variants (Push Button, Switch, Checkboxes,
Radio Button), so a component only has to draw what the table says for its state.

Where the kit leaves something out, the value comes from WAVEOS_ADDITIONS below, and each
one says why. Nothing else is added. Run it again after the kit changes:

  python3 build.py path/to/tokens.json path/to/components.json

The output depends on nothing but the two files, so running it twice gives the same
files, byte for byte.
"""

import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent

# The kit's collections, by id. (The decoded file also has library copies of some of
# them under other ids; those repeat values and are not read.)
APPEARANCE = "1:12195"
SIZES = "465:54"
KIT = "474:101"

# The order of Design.ControlSize in src/Design.h, and the kit's names for the modes.
SIZE_MODES = ["Mini", "Small", "Medium", "Large", "XL"]

# The component sets the control looks are read from.
PUSH_BUTTON = "121:11923"
SWITCH = "121:12161"
CHECKBOX = "497:3757"
RADIO_BUTTON = "121:12141"
KNOB = "475:191"
# Single components read for measurements: a window, a sheet, a group box, the focused
# text field (the kit's only focus ring), and the glass materials.
WINDOW = "683:16442"
SHEET = "121:11423"
GROUP_BOX = "121:11265"
FOCUSED_FIELD = "479:5478"
GLASS_SETS = {"large": "483:9237", "medium": "483:9250", "small": "483:9263"}

# What the kit does not give, or gives wrong. Each is used where the kit's value would
# be; Tokens.qml marks them.
WAVEOS_ADDITIONS = {
    # The kit leaves these two opaque black in Dark: unfinished. WaveOS uses these dark
    # values instead: the accent, which is the same blue in both appearances, and the
    # destructive red.
    "controlsTint.dark": "#007AFFFF",
    "controlsDestructiveRed.dark": "#FF4245FF",
    # A control's backing is a plain black layer at some opacity in the kit, the same in
    # both appearances, and the kit has no dark controls to say otherwise. In Dark it is
    # white at the same opacity: the rule the kit's own "Fills - Opaque" colours follow
    # (black at 10% in Light is white at 10% in Dark). The black that darkens a coloured
    # control while it is pressed stays black.
    "controlFill.light": "#000000FF",
    "controlFill.dark": "#FFFFFFFF",
    "controlShade.light": "#000000FF",
    "controlShade.dark": "#000000FF",
    # The circle and bars on a switch that has its On/Off labels shown are #C6C6C6 in the
    # kit, burnt into what is under them, in both appearances. The kit's matching dark
    # colour ("Text - Vibrant/Tertiary - Dark") is #414141 added onto what is under it;
    # Qt Quick cannot add, and white at 0x41/0xFF is what comes nearest.
    "switchMark.light": "#C6C6C6FF",
    "switchMark.dark": "#FFFFFF41",
    # A window: white in the kit, which has no dark window. WaveOS's dark window as it
    # is drawn (44,46,48 all through), not #1E1E1E, which no window shows.
    "windowBackground.dark": "#2C2E30FF",
    # The page of a document or a text view, darker than the window round it in Dark.
    "textBackground.light": "#FFFFFFFF",
    "textBackground.dark": "#1E1E1EFF",
    # The line just inside a window's edge: none in Light; in Dark, one point of
    # 82,84,85 round the window.
    "windowRim.light": "#00000000",
    "windowRim.dark": "#525455FF",
    # A window's sidebar (its glass inside the window's edge): what is behind the window,
    # blurred and its colour made stronger (`saturation` in the panel's look), shows
    # through this fill. Fitted to Settings' sidebar over the Wave wallpaper (224-237,
    # 246-248, 253-254 in Light; 32,36,39 in Dark, darker than the window's 41,45,48), with
    # the window manager's blur to come out as fill + (1 - opacity) x the strengthened
    # blur (the Liquid Wave fit of fit.json, glass-regular, predicts the sidebar to the
    # level). Light: #FEFEFE at 90%, saturation 3.4; Dark: #242424 at
    # 95%, saturation 1.6, so that the dark sidebar stays a neutral grey a little darker
    # than the window over any wallpaper, as WaveOS's does.
    "sidebarGlass.light": "#FEFEFEE6",
    "sidebarGlass.dark": "#242424F2",
    # The same sidebar in a window not in use: WaveOS stops showing the desktop through it
    # and draws it flat (an inactive Files: 245 on white in Light, 43,44,46 on 45,46,48
    # in Dark).
    "sidebarGlassInactive.light": "#F5F5F5FF",
    "sidebarGlassInactive.dark": "#2B2C2EFF",
    # The Small glass of a window's toolbar controls. The window manager blurs only what is
    # behind a window, so in a window this glass lies on the window's own opaque background
    # and its fill is all that shows. The kit's dark fill (#181818 at 42%) there reads as a
    # hole in the toolbar; WaveOS's dark toolbar controls are lighter than the bar, so in
    # Dark it is white at 7% (about 59 on the 44 window). Light keeps the kit's fill.
    "toolbarGlass.dark": "#FFFFFF12",
    # The ring round each traffic light: the kit draws a light grey one (its quaternary
    # label), which WaveOS does not; there each light has a thin ring of a deeper shade
    # of its own colour (the middle of the edge pixels round each light, in sRGB as the
    # fills below).
    # A usable toolbar button's symbol (Back, Share): the kit's vibrant primary label is
    # black at 90% (26 on white); WaveOS draws these at 65-66 on white, black at 75%.
    # Dark keeps the kit's.
    "toolbarSymbol.light": "#000000BF",
    "toolbarSymbol.dark": "#FFFFFFF5",
    # A window's title: WaveOS draws it in black at 70% (76-77 on white in Notes, Files,
    # Passwords, Font Book, Dictionary, Console and Settings), the kit in its primary
    # label (85%). Dark keeps the kit's.
    "windowTitle.light": "#000000B3",
    "windowTitle.dark": "#FFFFFFD9",
    "windowControlCloseRim": "#E4252CFF",
    "windowControlMinimizeRim": "#F0B300FF",
    "windowControlZoomRim": "#09AA33FF",
    # The traffic lights of a window not in use: an opaque grey with a ring a shade off it,
    # darker in Light and lighter in Dark, not the kit's translucent fill (220 ringed 210
    # in Light, 79,81,83 ringed 90,92,93 in Dark).
    "windowControlInactive.light": "#DCDCDCFF",
    "windowControlInactive.dark": "#4F5153FF",
    "windowControlInactiveRim.light": "#D2D2D2FF",
    "windowControlInactiveRim.dark": "#5A5C5DFF",
    # The kit has no motion. How long a switch's knob takes to cross, and the curve it
    # takes (Easing.BezierSpline: two control points, then 1, 1): WaveOS's spring, which
    # goes a touch past and settles.
    "switchKnobDuration": 300,
    "switchKnobCurve": [0.2, 1.2, 0.35, 1.0, 1.0, 1.0],
}

# Kit colours that WaveOS draws otherwise, as "name.light" or "name.dark". Each was
# measured from the rendered controls and replaces the kit's value where it is more than a
# level, or more than 1 % of alpha, away from it.
MEASURED = {
    # the accent: the kit's tint is #0D6FFF; WaveOS fills with #007AFF.
    "controlsTint.light": "#007AFFFF",
    # quinarySystemFillColor: black or white at 1 %, not the kit's 2 %.
    "fillsOpaqueQuinary.light": "#00000002",
    "fillsOpaqueQuinary.dark": "#FFFFFF02",
    # systemGrayColor in Dark.
    "graysGray.dark": "#98989DFF",
}

# Kit names that are spelt wrong, mended in the names written out.
TYPOS = {"Disabeld": "Disabled", "WIndow": "Window"}
# Variables that are the kit's own scaffolding, not part of the design.
SKIPPED_SIZES = {"Test"}
# Text styles with a name of their own here: the kit's name would make a poor one.
TEXT_STYLE_NAMES = {"XLTitle1": "extraLargeTitle"}


def fail(message):
    sys.exit(f"build.py: {message}")


def camel(name):
    """A kit name as a QML/C++ identifier: "Labels - Vibrant (Use Plus Lighter | Darker)/
    Primary" is labelsVibrantPrimary. Parenthesised remarks are the kit's notes to
    designers and are left out."""
    for wrong, right in TYPOS.items():
        name = name.replace(wrong, right)
    name = re.sub(r"\([^)]*\)", " ", name)
    words = [w for w in re.split(r"[^A-Za-z0-9]+", name) if w]
    if not words:
        fail(f"no identifier in {name!r}")
    first = words[0][0].lower() + words[0][1:]
    return first + "".join(w[0].upper() + w[1:] for w in words[1:])


def argb(hex_rgba):
    """The kit's #RRGGBBAA as Qt's #AARRGGBB, in lower case."""
    h = hex_rgba.lstrip("#")
    if len(h) != 8:
        fail(f"not a colour: {hex_rgba}")
    return "#" + (h[6:8] + h[0:6]).lower()


def qrgb(hex_rgba):
    """The kit's #RRGGBBAA as a QRgb literal (0xAARRGGBB)."""
    h = hex_rgba.lstrip("#")
    return "0x" + (h[6:8] + h[0:6]).upper()


def alpha(hex_rgba):
    return int(hex_rgba[-2:], 16) / 255


def num(value):
    """A number as it is written out: no trailing zeros, at most four decimals."""
    if isinstance(value, bool):
        fail("a flag is not a number")
    text = f"{round(float(value), 4):.4f}".rstrip("0").rstrip(".")
    return "0" if text == "-0" else text


def collection(tokens, cid):
    for c in tokens["variableCollections"]:
        if c["id"] == cid:
            return c
    fail(f"no variable collection {cid}")


# ---------------------------------------------------------------------------- colours

def read_colours(tokens):
    """Every colour of the Appearance collection, as name -> (light, dark), with the
    additions."""
    colours = {}
    for name, var in collection(tokens, APPEARANCE)["variables"].items():
        if var.get("deleted") or var["type"] != "COLOR":
            continue
        key = camel(name)
        if key in colours:
            fail(f"two colours named {key}")
        colours[key] = [var["values"]["Light"], var["values"]["Dark"]]
    for key in ("controlsTint", "controlsDestructiveRed"):
        if colours[key][1] != "#000000FF":
            fail(f"the kit now has a dark {key}; drop the addition for it")
        colours[key][1] = WAVEOS_ADDITIONS[f"{key}.dark"]
    for key in ("controlFill", "controlShade", "switchMark"):
        colours[key] = [WAVEOS_ADDITIONS[f"{key}.light"], WAVEOS_ADDITIONS[f"{key}.dark"]]
    for name, value in MEASURED.items():
        key, mode = name.rsplit(".", 1)
        colours[key][0 if mode == "light" else 1] = value
    return dict(sorted(colours.items()))


# The names a control's look uses for a colour. A layer or label bound to one of the
# kit's variables is named after it, except for the accent: the kit's tint and its blue
# are where the accent the user chose goes.
ROLE_FOR_VARIABLE = {
    "Appearance/Controls/Tint": "accent",
    "Appearance/Accents/Blue": "accentLabel",
}


def colour_name(var):
    if var in ROLE_FOR_VARIABLE:
        return ROLE_FOR_VARIABLE[var]
    if not var.startswith("Appearance/"):
        fail(f"a colour from outside the Appearance collection: {var}")
    return camel(var[len("Appearance/"):])


def bound_colour(f):
    """The palette colour of a paint bound to one of the kit's variables, or None for an
    unbound paint. This is the only place a bound colour is read, for every table
    (controls, second set, containers): it is the variable's own value, Light and Dark as
    the palette has them, and only the layer's opacity is laid on it.

    The paint's hex is not read. Figma reports a bound colour's alpha a second time as
    the paint's opacity, and the decoded hex has the two multiplied: Labels/Primary
    (#000000D9) comes as #000000B8 with an opacity of 0.85, Fills - Opaque/Quaternary
    (#00000008) as #00000000 with 0.03. Every bound paint in the kit with an opacity has
    exactly its variable's alpha there, so there is no opacity of the paint's own to keep.
    (Unbound paints and fill styles have their opacity once in the hex, and are read as
    they are.)"""
    if "var" not in f:
        return None
    return colour_name(f["var"])


def paint(layer):
    """The one solid paint of a layer: its colour's name and its opacity. A bound paint
    is its variable at the layer's opacity (bound_colour); an unbound one is one of the
    two greys the controls use unbound."""
    fills = [f for f in layer.get("fills", []) + layer.get("strokes", []) if f.get("type") == "SOLID"]
    if len(fills) != 1:
        fail(f"layer {layer['name']!r} has {len(fills)} paints, expected one")
    f = fills[0]
    opacity = layer.get("opacity", 1)
    name = bound_colour(f)
    if name is not None:
        return name, opacity
    if f["hex"] == "#FFFFFFFF":
        return "labelsWhite", opacity
    if f["hex"] == "#C6C6C6FF":
        return "switchMark", opacity
    fail(f"unbound colour {f['hex']} on {layer['name']!r}")


# ---------------------------------------------------------------------------- sizes

def read_metrics(tokens):
    metrics = {}
    for name, var in collection(tokens, SIZES)["variables"].items():
        if var.get("deleted") or name in SKIPPED_SIZES:
            continue
        key = camel(name)
        if key in metrics:
            fail(f"two sizes named {key}")
        metrics[key] = [var["values"][m] for m in SIZE_MODES]
    return dict(sorted(metrics.items()))


# ---------------------------------------------------------------------------- type

# WaveOS's interface font is Inter (system/fixed-look), and what brings it to the kit's
# type is measured (menus, Control Center, Settings and the Store at 2x, against the same
# words drawn by Qt in WaveOS at 1x):
# - Spacing. From 11 to 13 px Inter is 1.5 to 3% wider than the kit's type and is drawn
#   0.15 px closer; at 15 px 3% wider, 0.3 closer. From DISPLAY_FROM up the kit uses its
#   display cut, and this draws Inter's, Inter Display, which at 22 px semibold comes to
#   the kit's height and, 0.3 px closer, its width. 17, 26 and 48 px were not measured and
#   take their neighbours' way; 10 px stays as Inter draws it.
# - Weight. The kit's medium (510) at 13 px, the weight of the names in menus,
#   sidebars and settings rows and of a control's label, is drawn in Inter's regular:
#   WaveOS draws those with the ink of Inter's regular to a few per cent, where Inter's
#   medium carries 15% more. Its bold at 22 px is drawn in Inter Display's semibold, which
#   has its ink to 2% (the bold 13% more).
# The text styles are written with these; components drawing the kit's other fonts ask
# Tokens.textWeight() and textSpacing(). The kit's own tracking, where it gives one, is kept.
INTERFACE_TRACKING = {11: -0.15, 12: -0.15, 13: -0.15, 15: -0.3, 17: -0.4, 22: -0.3, 26: -0.4, 48: -0.8}
INTERFACE_WEIGHT = {(13, 500): 400, (22, 700): 600}
DISPLAY_FROM = 20


def interface_tracking(size, kit_tracking):
    return kit_tracking if kit_tracking else INTERFACE_TRACKING.get(size, 0)


def interface_weight(size, weight):
    return INTERFACE_WEIGHT.get((size, weight), weight)


def read_text_styles(tokens, label):
    styles = {}
    for name, style in tokens["textStyles"].items():
        if style.get("deleted"):
            continue
        key = TEXT_STYLE_NAMES.get(name, camel(name))
        value = {"size": style["size"], "weight": interface_weight(style["size"], style["weight"]),
                 "lineHeight": style["lineHeight"],
                 "tracking": interface_tracking(style["size"], style.get("trackingPx", 0))}
        if key in styles:
            # "Subheadline/Regular (2)" repeats Subheadline/Regular.
            if styles[key] != value:
                fail(f"two different text styles named {key}")
            continue
        styles[key] = value
    # The label of a push button, checkbox or radio button: not one of the named styles
    # (those are Regular or Semibold; a control's label is Medium).
    styles["controlLabel"] = {"size": label["size"], "weight": interface_weight(label["size"], label["weight"]),
                              "lineHeight": label["lineHeight"],
                              "tracking": interface_tracking(label["size"], label.get("trackingPx", 0))}
    return dict(sorted(styles.items()))


# ---------------------------------------------------------------------------- effects

def shadow(effect):
    return {"x": effect.get("x", 0), "y": effect.get("y", 0), "blur": effect["blur"],
            "spread": effect.get("spread", 0), "color": effect["hex"],
            "inner": effect["type"] == "INNER_SHADOW"}


def read_effects(tokens):
    shadows, blurs = {}, {}
    for name, style in tokens["effectStyles"].items():
        effects = style["effects"]
        if all(e["type"] == "BACKGROUND_BLUR" for e in effects):
            blurs[camel(name)] = effects[0]["blur"]
        else:
            shadows[camel(name)] = [shadow(e) for e in effects]
    kit = {camel(n): v["values"]["Mode 1"] for n, v in collection(tokens, KIT)["variables"].items()
           if v["type"] == "FLOAT"}
    return dict(sorted(shadows.items())), dict(sorted(blurs.items())), dict(sorted(kit.items()))


def read_canvas(tokens):
    """The kit's own canvas colours: what its components are laid out on in the file, not
    part of the design. The gallery lays the light controls on the same, to be compared
    with pictures of the kit."""
    return dict(sorted(("kit" + camel(n)[0].upper() + camel(n)[1:], v["values"]["Mode 1"])
                       for n, v in collection(tokens, KIT)["variables"].items() if v["type"] == "COLOR"))


def glass_effect(effect):
    keys = ("radius", "refractionRadius", "refractionIntensity", "specularAngle", "specularIntensity",
            "bevelSize", "chromaticAberration", "splay", "reflectionDistance")
    out = {k: effect[k] for k in keys if k in effect}
    out["shadow"] = effect["hex"]
    out["shadowOffset"] = effect.get("offset", [0, 0])
    return out


# ---------------------------------------------------------------------------- components

class Kit:
    def __init__(self, components):
        self.byid = {c["id"]: c for c in components["components"]}
        self.sets = {s["id"]: s for s in components["componentSets"]}

    def component(self, cid):
        if cid not in self.byid:
            fail(f"no component {cid}")
        return self.byid[cid]

    def variants(self, set_id):
        return [self.byid[v] for v in self.sets[set_id]["variants"]]


def child(layer, name):
    for c in layer.get("children", []):
        if c["name"] == name:
            return c
    return None


STATES = {"Idle": "idle", "Clicked": "clicked", "Disabled": "disabled", "Disabeld": "disabled"}
WINDOW_STATES = {"True": "active", "False": "inactive"}
SELECTIONS = {"Off": "off", "On": "on", "Mixed": "mixed"}
PUSH_STYLES = {
    "Bordered Neutral": "neutral", "Bordered Colored": "colored", "Bordered Secondary": "secondary",
    "Bordered Destructive": "destructive", "Default / Preferred": "preferred",
    "Borderless": "borderless", "Borderless (Bezel shows On)": "borderlessBezel",
}


def bezel(instance):
    """The layers of a control's backing (an instance of the kit's _Control Backgrounds
    or _Tracks), bottom first, as [colour name, opacity], and the opacity of the whole.
    The first black layer is the backing itself; a black one over a colour darkens it
    while pressed. Blend modes are not kept: on an opaque window they change these by a
    level or two at most, and Qt Quick draws everything with plain alpha."""
    if instance is None:
        return [], 1
    layers = []
    for frame in instance.get("children", []):
        f = frame["fills"][0]
        var = f.get("var")
        if var in ("Appearance/Controls/Tint", "Appearance/Controls/Destructive Red"):
            name = bound_colour(f)
        elif var in (None, "Appearance/Grays/Black") and f["hex"] == "#000000FF":
            name = "controlShade" if layers else "controlFill"
        else:
            fail(f"unexpected backing layer {frame['name']!r} ({var or f['hex']})")
        layers.append([name, frame.get("opacity", 1)])
    return layers, instance.get("opacity", 1)


def push_button_looks(kit):
    looks = {}
    for v in kit.variants(PUSH_BUTTON):
        p = v["variant"]
        key = ".".join([PUSH_STYLES[p["Style"]], "on" if p["On"] == "True" else "off",
                        STATES[p["State"]], WINDOW_STATES[p["Active Window"]]])
        layers, opacity = bezel(child(v["layers"], "BG"))
        label, label_opacity = paint(child(v["layers"], "Label"))
        looks[key] = {"bezel": layers, "bezelOpacity": opacity, "label": label, "labelOpacity": label_opacity}
    return dict(sorted(looks.items()))


def switch_looks(kit):
    looks = {}
    for v in kit.variants(SWITCH):
        p = v["variant"]
        key = ".".join([SELECTIONS[p["Selection"]], STATES[p["State"]], WINDOW_STATES[p["Active Window"]]])
        root = v["layers"]
        layers, opacity = bezel(child(root, "Track"))
        knob = child(root, "Knob")
        normal = [f for f in knob["fills"] if f.get("type") == "SOLID" and "blend" not in f]
        inset = root["layout"]["padding"][3]
        mark_frame = child(root, "AX Label")
        mark = mark_frame["children"][0]
        mark_colour, mark_opacity = paint(mark)
        looks[key] = {
            "bezel": layers, "bezelOpacity": opacity,
            # A knob with no plain paint is the clear glass one, drawn by its rim alone.
            "knobFill": normal[0]["hex"] if normal else "#00000000",
            "knobGlass": any(e["type"] == "INNER_SHADOW" for e in knob.get("effects", [])),
            "knobOpacity": knob.get("opacity", 1),
            "trailing": knob["x"] > inset,
            "mark": {"|": "on", "—": "mixed", "O": "off"}[mark["name"]],
            "markColor": mark_colour,
            "markOpacity": mark_opacity * mark_frame.get("opacity", 1),
        }
    return dict(sorted(looks.items()))


def toggle_looks(kit, set_id, box_name):
    """Checkboxes and radio buttons: the box, the glyph in it, and the label."""
    looks = {}
    for v in kit.variants(set_id):
        p = v["variant"]
        key = ".".join([SELECTIONS[p["Selection"]], STATES[p["State"]], WINDOW_STATES[p["Active Window"]]])
        box = child(v["layers"], box_name)
        layers, opacity = bezel(child(box, "BG"))
        look = {"bezel": layers, "bezelOpacity": opacity}
        glyphs = [c for c in box["children"] if c["name"] != "BG"]
        if glyphs:
            g = glyphs[0]
            look["glyph"] = {"Checkmark": "check", "Dash": "dash", "Dot": "dot"}[g["name"]]
            look["glyphColor"], look["glyphOpacity"] = paint(g)
        else:
            look["glyph"], look["glyphColor"], look["glyphOpacity"] = "", "", 0
        look["label"], look["labelOpacity"] = paint(child(v["layers"], "Label"))
        looks[key] = look
    return dict(sorted(looks.items()))


def read_components(kit, colours):
    window = {c["variant"]["Type"]: c["layers"] for c in kit.variants(WINDOW)}
    # A sheet is a window inside a frame of its own; the window has the shape.
    sheet = child(kit.component(SHEET)["layers"], "Window")
    group_box = kit.component(GROUP_BOX)["layers"]
    field = kit.component(FOCUSED_FIELD)["layers"]
    thick, thin = child(field, "Focus Ring Thick")["effects"][0], child(field, "Focus Ring Thin")["effects"][0]
    knobs = {c["variant"]["State"]: c["layers"] for c in kit.variants(KNOB)}
    label = child(kit.variants(PUSH_BUTTON)[0]["layers"], "Label")["text"]

    colours["windowBackground"] = [window["Default"]["fills"][0]["hex"], WAVEOS_ADDITIONS["windowBackground.dark"]]
    for key in ("textBackground", "windowRim", "sidebarGlass", "sidebarGlassInactive"):
        colours[key] = [WAVEOS_ADDITIONS[f"{key}.light"], WAVEOS_ADDITIONS[f"{key}.dark"]]
    shapes = {
        "windowRadius": window["Default"]["radius"],
        "windowTitlebarRadius": window["Titlebar"]["radius"],
        "sheetRadius": sheet["radius"],
        "groupBoxRadius": group_box["radius"],
        # The focus ring: two rings outside the control's own shape, a wide faint one
        # and a narrow one over its inner edge, in the accent colour (#007AFF in the
        # kit, which is the accent there).
        "focusRingWidth": thick["spread"],
        "focusRingOpacity": alpha(thick["hex"]),
        "focusRingInnerWidth": thin["spread"],
        "focusRingInnerOpacity": alpha(thin["hex"]),
    }
    # The On/Off marks of a switch, centred in the room the knob leaves. They are the
    # same at every size.
    for v in kit.variants(SWITCH):
        mark = child(v["layers"], "AX Label")["children"][0]
        kind = {"|": "On", "—": "Mixed", "O": "Off"}[mark["name"]]
        if kind == "Off":
            shapes["switchMarkOffSize"] = mark["w"]
            shapes["switchMarkOffStroke"] = mark["strokeWeight"]
        else:
            shapes[f"switchMark{kind}Width"] = mark["w"]
            shapes[f"switchMark{kind}Height"] = mark["h"]
    groups = {
        "windowShadow": [shadow(e) for e in window["Default"]["effects"]],
        "switchKnobShadow": [shadow(e) for e in knobs["Idle"]["effects"]],
        "switchKnobGlassShadow": [shadow(e) for e in knobs["Clicked"]["effects"] if e["type"] == "INNER_SHADOW"],
    }
    glass = {}
    for size, set_id in sorted(GLASS_SETS.items()):
        for v in kit.variants(set_id):
            mode = "_".join(v["variant"][k] for k in sorted(v["variant"]))
            layers = v["layers"]
            fx = [e for c in layers["children"] for e in c.get("effects", [])]
            glass[f"{size}_{mode}"] = {
                # The material's shape is on its layers, not on the component.
                "radius": max(c.get("radius", 0) for c in layers["children"]),
                "fills": [{"color": f["hex"], "blend": f.get("blend", "NORMAL"), "layerOpacity": c.get("opacity", 1)}
                          for c in layers["children"] for f in c.get("fills", []) if f.get("type") == "SOLID"],
                "shadow": [shadow(e) for e in fx if e["type"] in ("DROP_SHADOW", "INNER_SHADOW")],
                "glass": [glass_effect(e) for e in fx if e["type"] == "GLASS"],
            }
    return shapes, groups, glass, label


# ---------------------------------------------------------------------------- containers
#
# Menus, popovers, tool tips, alerts, sheets, notifications, window chrome, toolbars,
# sidebars, lists, forms and the Liquid Wave materials: the surfaces controls sit on.
# container_looks() reads them all from the kit, and with_containers() writes them at the
# end of Tokens.qml, each as one table (menuLooks, popoverLooks, ...). They are not in
# tokens.h: nothing written in C++ draws them.
#
# Colours here are read with KitColours. A bound paint is read as everywhere else
# (bound_colour: the variable's colour at the layer's opacity); KitColours adds names for
# the unbound ones the containers carry, and plain-alpha twins of the vibrant greys.

MENU = "483:8811"
MENU_BG = "488:1821"
MENU_ITEM = "121:12600"
MENU_HEADER = "483:8680"
MENU_SEPARATOR = "121:12604"
POPOVER = "121:11291"
TOOLTIP = "0:2793"
ALERT = "121:11186"
ALERT_BUTTONS = "121:11170"
DIALOG_OVERLAY = "682:4331"
DIALOG_SMALL = "171:9049"
NOTIFICATION = "130:10293"
WINDOW_CONTROLS = {"standard": "488:17656", "utility": "488:17661"}
TITLE_BAR = "651:9252"
UTILITY_PANEL = "585:3375"
WINDOW_BUTTON = "648:4796"
BUTTON_GROUP = "647:1886"
GROUP_BUTTONS = {"medium": "641:1751", "xl": "598:13336"}
SIDEBAR_ITEM = "121:11514"
SIDEBAR_FOLDER = "655:2306"
SIDEBAR_HEADER = "195:8503"
SIDEBAR_DISCLOSURE = "121:11475"
LIST_PRIMARY = "121:12646"
LIST_SECONDARY = "121:12779"
COLUMN_HEADER = "121:12610"
GROUP_TITLE = "0:2566"
LEADING_ACCESSORIES = "121:12901"
TRAILING_ACCESSORIES = "121:12986"
FORM_CHEVRON = "243:3698"
ACCESSORY_ICONS = {"small": "121:12827", "large": "121:12864"}
# The kit's example of a window with a sidebar, a toolbar and a grouped form: where it
# shows how the pieces are put together (the sidebar's panel, the toolbar's spacing, the
# form's groups and rows), the measurements are read from it.
FORM_EXAMPLE = "2548:2849"
# Figma's corner smoothing, which the kit uses throughout: a corner of radius r starts
# (1 + smoothing) * r from the corner. Only read back where a corner is known by its path.
CORNER_SMOOTHING = 0.6

# Colours the kit leaves unbound that are none of its variables or fill styles. Each is
# (the palette colour it is, or a new one as [light, dark], and why).
UNBOUND_COLOURS = {
    # The blue of a selected list row: the accent.
    "#2962D9FF": ("accent", "the selected row of a list is the accent"),
    # The blue of a selected sidebar item's symbol (#007AFF, the old system blue).
    "#007AFFFF": ("accentLabel", "a selected sidebar item's symbol is in the accent"),
    # The traffic lights: the kit has them in Light only, paler than WaveOS draws them.
    # WaveOS draws them the same in both appearances, in the colours measured.
    "#FF736AFF": (["#FE5054FF", "#FE5054FF"], "the close button, the same in both appearances"),
    "#FEBC2EFF": (["#F9BF00FF", "#F9BF00FF"], "the minimise button, the same in both appearances"),
    "#19C332FF": (["#2EBE4EFF", "#2EBE4EFF"], "the zoom button, the same in both appearances"),
    # A window title's subtitle: an opaque grey of no variable. Its nearest label colour.
    "#999999FF": ("labelsSecondary", "an unbound grey; the nearest of the kit's label colours"),
}
# New palette colours from UNBOUND_COLOURS, by their hex.
UNBOUND_NAMES = {"#FF736AFF": "windowControlClose", "#FEBC2EFF": "windowControlMinimize",
                 "#19C332FF": "windowControlZoom"}
# Where the kit has a container in Light only, its Dark: the Liquid Wave it is made of
# (the menu's backing is the Medium glass's Light fill, layer for layer), or for the
# popover, which has a fill of its own, the same Medium glass.
GLASS_SIZES = ("large", "medium", "small")

# The traffic lights' marks while the pointer is over them: WaveOS draws a cross, a bar and
# two arrows in dark grey; the kit draws none. Their colour and opacity, and how much of
# the button the mark spans.
WINDOW_CONTROL_MARK = {"color": "graysBlack", "opacity": 0.5, "span": 0.5}
# The hairline between the buttons of a toolbar group where WaveOS draws one (Back and
# Forward) and between two segments neither of which is chosen: the kit has none. It is
# one point of 242 on the capsule's 255, black at 5%, 20 points high on the 36-point
# capsule; on the Medium capsule 8 shorter, as the capsule is 12 lower and the line keeps
# to its middle.
GROUP_DIVIDER = {"colour": ["controlFill", 0.051], "width": 1, "height": {"medium": 12, "xl": 20}}
# The pop-up button inside a form's row (Settings' every in-row pop-up), which the
# kit has not: no backing, the value in the primary label colour, then the double chevron
# on a round disc of the secondary fill. The disc is 20 across, black at 8% on the row
# (227 on 246), its right edge 13.5 from the box's edge, so
# 3.5 in from the button's end at the row's 10-point margin, where a switch ends; the value
# ends 13 before the disc; the chevron is the label colour, 10 high and 7 wide. Disabled
# ("Immediately" in Lock Screen) the value and chevron are at about a third (173 on 246)
# and the disc at half (236). Held, the disc is the primary fill, twice as deep (WaveOS
# draws no still of it).
POP_UP_FORM = {
    "discSize": 20, "discInset": 3.5, "labelSpacing": 13,
    "disc": ["fillsOpaqueSecondary", 1], "discHeld": ["fillsOpaquePrimary", 1],
    "label": "labelsPrimary", "indicator": "chevronUpDown", "indicatorColor": "labelsPrimary",
    "indicatorHeight": 10,
    "disabledOpacity": 0.35, "discDisabledOpacity": 0.5,
}
# A sidebar item in a window that is not in use: WaveOS greys the selected item's symbol;
# the kit has no such variant. It takes the label's colour.
SIDEBAR_INACTIVE_SYMBOL = "labelsVibrantPrimary"


def find(layer, name):
    """The first layer called `name` at any depth under `layer` (not `layer` itself), or
    None. Each layer's own children are looked at before their children's."""
    for c in layer.get("children", []):
        if c["name"] == name:
            return c
        found = find(c, name)
        if found is not None:
            return found
    return None


def need(layer, name):
    found = find(layer, name)
    if found is None:
        fail(f"no layer {name!r} under {layer['name']!r}")
    return found


def pad(layer):
    """A layer's auto layout padding as [top, right, bottom, left]."""
    return list(layer["layout"]["padding"])


def font_of(layer):
    t = layer["text"]
    return {"size": t["size"], "weight": t["weight"],
            "lineHeight": t["lineHeight"] if isinstance(t["lineHeight"], (int, float)) else t["size"],
            "tracking": t.get("trackingPx", 0)}


def drop_shadows(layer):
    return [shadow(e) for e in layer.get("effects", []) if e["type"] in ("DROP_SHADOW", "INNER_SHADOW")]


def rgba(hex_rgba):
    h = hex_rgba.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4, 6)]


def to_hex(r, g, b, a):
    return "#" + "".join(f"{round(max(0, min(1, v)) * 255):02X}" for v in (r, g, b, a))


def over(fills, layer_opacity=1):
    """The plain-alpha sum of a layer's ordinary (NORMAL) fills, bottom first, at the
    layer's opacity, as #RRGGBBAA. Fills in other blend modes are left out: Qt Quick has
    none of them."""
    r = g = b = a = 0.0
    for f in fills:
        if f.get("type") != "SOLID" or f.get("blend", "NORMAL") != "NORMAL":
            continue
        fr, fg, fb, fa = rgba(f["hex"])
        na = fa + a * (1 - fa)
        if na > 0:
            r, g, b = [(fc * fa + c * a * (1 - fa)) / na for fc, c in ((fr, r), (fg, g), (fb, b))]
        a = na
    return to_hex(r, g, b, a * layer_opacity)


class KitColours:
    """Names a palette colour for each paint of the kit, adding to the palette what is
    not in it yet. See the note at the top of this section."""

    def __init__(self, tokens, colours):
        self.colours = colours
        self.variables = collection(tokens, APPEARANCE)["variables"]
        # An unbound colour that is a variable's Light value is that variable. Where
        # several variables share a value, the first in this order.
        self.by_light = {}
        for name, var in sorted(self.variables.items(), key=lambda kv: (not kv[0].startswith("Labels"), kv[0])):
            if var.get("deleted") or var["type"] != "COLOR":
                continue
            self.by_light.setdefault(var["values"]["Light"].upper(), colour_name("Appearance/" + name))
        # An unbound colour that is the Light half of one of the kit's Light/Dark fill
        # styles (one plain paint in each) is that style.
        self.by_style = {}
        for name, style in sorted(tokens["fillStylesLightDark"].items()):
            light, dark = style["light"], style["dark"]
            if len(light) == 1 and len(dark) == 1 and light[0]["type"] == dark[0]["type"] == "SOLID":
                self.by_style.setdefault(light[0]["hex"].upper(), (camel(name), dark[0]["hex"]))

    def add(self, name, light, dark, note):
        if name in self.colours and self.colours[name] != [light, dark]:
            fail(f"the palette already has a different {name}")
        self.colours[name] = [light, dark]
        ADDITION_NOTES[name] = f"  // {note}"
        return name

    def name(self, paint, black="controlFill"):
        """[colour name, opacity] for one solid paint. Unbound black is `black`: the
        control fill (black in Light, white in Dark) by default, or controlShade where
        it darkens in both appearances. A vibrant grey is its plain-alpha twin (vibrant)."""
        name, opacity = self._name(paint, black)
        return [self.vibrant(name), opacity]

    def vibrant(self, name):
        """The kit's vibrant greys (Labels - Vibrant, Fills - Vibrant) are made to be
        burnt into what is under them in Light (Plus Darker) and added onto it in Dark
        (Plus Lighter): #BFBFBF takes away a quarter, #404040 adds a quarter. Drawn
        plainly they come out wrong on glass, the dark ones nearly invisible. Each has a
        twin here that does with plain alpha what the blend does: black at what the Light
        grey takes away, white at what the Dark grey adds (as switchMark does)."""
        if not (name.startswith("labelsVibrant") or name.startswith("fillsVibrant")):
            return name
        light, dark = self.colours[name]
        lr, lg, lb, la = rgba(light)
        dr, dg, db, da = rgba(dark)
        if la < 1 or da < 1 or not (lr == lg == lb and dr == dg == db):
            return name
        return self.add(name + "Alpha", to_hex(0, 0, 0, 1 - lr), to_hex(1, 1, 1, dr),
                        f"{name} as plain alpha: what its blend takes away in Light, adds in Dark")

    def _name(self, paint, black):
        if paint.get("type") != "SOLID":
            fail(f"not a solid paint: {paint}")
        bound = bound_colour(paint)
        if bound is not None:
            return [bound, 1]
        h = paint["hex"].upper()
        if h in UNBOUND_COLOURS:
            target, why = UNBOUND_COLOURS[h]
            if isinstance(target, list):
                return [self.add(UNBOUND_NAMES[h], target[0], target[1], f"WAVEOS_ADDITIONS: {why}"), 1]
            return [target, 1]
        if h in self.by_light:
            return [self.by_light[h], 1]
        if h in self.by_style:
            style, dark = self.by_style[h]
            return [self.add(style, h, dark, "the kit's fill style of this name"), 1]
        r, g, b, a = rgba(h)
        if (r, g, b) == (0, 0, 0):
            return [black, a]
        if (r, g, b) == (1, 1, 1):
            return ["labelsWhite", a]
        # A variable's colour at an opacity of its own (the alert's red wash).
        for name, var in sorted(self.variables.items()):
            value = var["values"].get("Light", "") if var["type"] == "COLOR" else ""
            if value.upper()[:7] == h[:7] and value.upper().endswith("FF"):
                return [camel(name), a]
        fail(f"no colour for the unbound {h}")

    def layer(self, layer, black="controlFill"):
        """The one solid fill (or stroke, if it has no fill) of a layer, at its opacity."""
        paints = [f for f in layer.get("fills", []) if f.get("type") == "SOLID"] or \
                 [f for f in layer.get("strokes", []) if f.get("type") == "SOLID"]
        if len(paints) != 1:
            fail(f"layer {layer['name']!r} has {len(paints)} solid paints, expected one")
        name, opacity = self.name(paints[0], black)
        return [name, round(opacity * layer.get("opacity", 1), 4)]

    def stroke(self, layer, black="controlFill"):
        paints = [f for f in layer.get("strokes", []) if f.get("type") == "SOLID"]
        if len(paints) != 1:
            fail(f"layer {layer['name']!r} has {len(paints)} strokes, expected one")
        return self.name(paints[0], black)

    def fill_or_none(self, layer, black="controlFill"):
        return self.layer(layer, black) if [f for f in layer.get("fills", []) if f.get("type") == "SOLID"] else None


def glass_looks(kit, kc):
    """The three Liquid Wave materials: for each size (and the small one's tinted
    Primary state), its corners, its ordinary fill in each appearance, its shadow, and
    the glass effect's frost (blur), specular light and bevel."""
    looks = {}
    for size, set_id in zip(GLASS_SIZES, (GLASS_SETS["large"], GLASS_SETS["medium"], GLASS_SETS["small"])):
        modes = {}
        for v in kit.variants(set_id):
            p = v["variant"]
            state = p.get("State", "Default")
            fill = v["layers"]["children"][0]
            effect = v["layers"]["children"][1]
            glass = [e for e in effect.get("effects", []) if e["type"] == "GLASS"][0]
            modes[(state, p["Mode"])] = (fill, glass)
        for state in sorted({s for s, _ in modes}):
            key = size if state == "Default" else size + state
            light, glass = modes[(state, "Light")]
            dark, _ = modes[(state, "Dark")]
            if state == "Primary":
                # The tinted glass: its colour is the tint under its white wash, the kit's
                # blue, which is where the accent goes.
                tints = [f for f in light["fills"] if f.get("blend") == "LINEAR_BURN"]
                fill = kc.name(tints[0]) if "var" in tints[0] else ["accentLabel", 1]
            else:
                name = "glass" + key[0].upper() + key[1:]
                fill = [kc.add(name, over(light["fills"], light.get("opacity", 1)),
                               over(dark["fills"], dark.get("opacity", 1)),
                               "the Liquid Wave material's plain fills, Light and Dark"), 1]
            if key == "small":
                # In a window, the Small glass lies on the window's opaque background: see
                # toolbarGlass in WAVEOS_ADDITIONS.
                fill = [kc.add("toolbarGlass", kc.colours[fill[0]][0], WAVEOS_ADDITIONS["toolbarGlass.dark"],
                               "the Small glass in a window, over its opaque background"), 1]
            looks[key] = {
                "radius": light["radius"],
                "fill": fill,
                "shadow": drop_shadows(light),
                "frost": glass["radius"],
                "specular": glass["specularIntensity"],
                "lightAngle": glass["specularAngle"],
                "bevel": glass["bevelSize"],
            }
    return looks


def menu_looks(kit, kc):
    bg = need(kit.component(MENU_BG)["layers"], "Fill")
    menu = kit.component(MENU)["layers"]
    items = {(v["variant"]["Type"], v["variant"]["Menu has Selection"], v["variant"]["State"]): v["layers"]
             for v in kit.variants(MENU_ITEM)}
    looks = {
        "radius": bg["radius"],
        "padding": pad(menu),
        "shadow": drop_shadows(bg),
        # The menu's backing is the Medium glass's Light fill exactly.
        "glass": "medium",
    }
    # Idle, highlighted (under the pointer or the keys: the kit's Hover for an item and
    # Hover + Key for a submenu's), disabled, and a submenu's item while the submenu is
    # open but the pointer has gone into it (the kit's Hover for a submenu's item).
    for action_state, submenu_state, state in (("Idle", "Idle", "idle"), ("Hover", "Hover + Key", "highlighted"),
                                               ("Disabled", "Disabled", "disabled"), ("Hover", "Hover", "open")):
        action = items[("Action", "True", action_state)]
        submenu = items[("Submenu", "True", submenu_state)]
        if state == "open":
            action = submenu
        shortcuts = find(action, "Shortcuts") or need(items[("Action", "True", "Idle")], "Shortcuts")
        look = {
            "label": kc.layer(need(action, "Label")),
            "symbol": kc.layer(need(action, "Symbol")["children"][0]),
            # A submenu's item has no checkmark; open, it keeps the idle one.
            "checkmark": kc.layer(need(items[("Action", "True", "Idle" if state == "open" else action_state)],
                                       "Frame")["children"][0]),
            "chevron": kc.layer(need(submenu, "Chevron")),
            "shortcut": kc.layer([c for c in shortcuts["children"] if c.get("visible", True)][0]),
        }
        highlight = find(submenu, "BG")
        # The highlight: for an item under the pointer, three fills burnt together, of
        # which the kit's blue on top is what shows (the accent); for an open submenu's
        # item, one grey fill.
        if highlight is None:
            look["highlight"] = None
        elif len(highlight["fills"]) == 1:
            look["highlight"] = kc.layer(highlight)
        else:
            look["highlight"] = kc.name([f for f in highlight["fills"] if f.get("blend") == "LINEAR_BURN"][0])
        looks[state] = look
    hover = items[("Action", "False", "Hover")]
    highlight = need(hover, "BG")
    plain = items[("Action", "False", "Idle")]
    checked = items[("Action", "True", "Idle")]
    check = need(checked, "Frame")["children"][0]
    keys = [c for c in need(plain, "Shortcuts")["children"]]
    looks.update({
        # How far the highlight reaches past the item on each side, and its corners.
        "highlightOutset": -highlight["x"],
        "highlightRadius": highlight["radius"],
        "spacing": plain["layout"]["spacing"],
        # With a checkmark column ("Menu has Selection"): where the item's symbol starts
        # and where the checkmark is, from the item's left edge.
        "checkColumn": need(checked, "Symbol")["x"],
        "checkmarkX": check["x"],
        "checkmarkWidth": check["w"],
        "checkmarkFont": font_of(check),
        "labelWeight": need(plain, "Label")["text"]["weight"],
        "chevronWeight": need(items[("Submenu", "False", "Idle")], "Chevron")["text"]["weight"],
        "chevronWidth": need(items[("Submenu", "False", "Idle")], "Chevron")["w"],
        # The shortcut column: one cell per key, a point apart.
        "shortcutKeyWidth": keys[0]["w"],
        "shortcutSpacing": need(plain, "Shortcuts")["layout"]["spacing"],
    })
    sep = kit.component(MENU_SEPARATOR)["layers"]
    line = sep["children"][0]
    header = kit.component(MENU_HEADER)["layers"]
    text = header["children"][0]
    looks.update({
        "separatorHeight": sep["h"],
        "separatorThickness": line["h"],
        "separator": kc.layer(line),
        "header": kc.layer(text),
        "headerFont": font_of(text),
        "headerSpacing": header["layout"]["spacing"],
    })
    return looks


def path_ends(path):
    """The points an SVG path's segments end at (not its curves' control points)."""
    ends = []
    for command, args in re.findall(r"([MLCZ])([^MLCZ]*)", path):
        numbers = [float(n) for n in re.findall(r"-?\d+(?:\.\d+)?", args)]
        if len(numbers) >= 2:
            ends.append((numbers[-2], numbers[-1]))
    return ends


def popover_looks(kit, kc):
    """The popover: a rounded panel and an arrow on one of its sides, from the outline
    the kit draws for each of the twelve directions."""
    variants = {v["variant"]["Arrow Direction"]: v["layers"] for v in kit.variants(POPOVER)}
    body = variants["South Center"]
    outline = body["children"][0]
    ends = path_ends(outline["fillPath"][0])
    height = body["h"]
    tip = max(ends, key=lambda p: p[1])
    # The arrow leaves the bottom edge where the edge's last straight stretch ends.
    edge = [x for x, y in ends if abs(y - height) < 1e-6]
    start = max(x for x in edge if x < tip[0])
    end = min(x for x in edge if x > tip[0])
    # Where a corner's curve begins along the left edge is (1 + smoothing) * radius.
    corner = min(y for x, y in ends if x == 0 and y > 0)
    # How far an arrow at the start of a side is from that end: its tip, in South Left.
    left = max(path_ends(variants["South Left"]["children"][0]["fillPath"][0]), key=lambda p: p[1])
    fill = outline["fills"][0]
    return {
        "radius": round(corner / (1 + CORNER_SMOOTHING), 4),
        "arrowDepth": tip[1] - height,
        "arrowWidth": round(end - start, 4),
        "arrowInset": left[0],
        # The kit's fill: white lightening what is under it, which plain alpha draws as
        # white at the same opacity. In Dark, the Medium glass (the kit has no dark one).
        "fill": [kc.add("popoverFill", fill["hex"], kc.colours["glassMedium"][1],
                        "the popover's fill; Dark: WAVEOS_ADDITIONS, the Medium glass's"), 1],
        "shadow": drop_shadows(outline),
    }


def tooltip_looks(kit, kc):
    tip = kit.component(TOOLTIP)["layers"]
    label = tip["children"][0]
    blur = [e for e in tip["effects"] if e["type"] == "BACKGROUND_BLUR"][0]
    return {
        "radius": tip["radius"],
        "padding": pad(tip),
        "fill": kc.layer(tip),
        "blur": blur["blur"],
        "shadow": drop_shadows(tip),
        "label": kc.layer(label),
        "font": font_of(label),
    }


def alert_looks(kit, kc):
    variants = {v["variant"]["Type"]: v["layers"] for v in kit.variants(ALERT)}
    stacked, side = variants["Stacked"], variants["Side-by-side"]
    glass = need(stacked, "Fill + Shadow")
    words = need(stacked, "Title + Description")
    title, message = need(words, "Title"), need(words, "Description")
    icon_row = need(stacked, "Icon")
    icon = icon_row["children"][0]
    buttons = {v["variant"]["Type"].lower(): v["layers"] for v in kit.variants(ALERT_BUTTONS)}
    return {
        "width": stacked["w"],
        "radius": glass["radius"],
        "glass": "medium",
        "padding": pad(stacked),
        "spacing": stacked["layout"]["spacing"],
        # The alert's own shadow, over the glass's.
        "shadow": drop_shadows(stacked),
        "textPadding": pad(words),
        "textSpacing": words["layout"]["spacing"],
        "title": kc.layer(title),
        "titleFont": font_of(title),
        "message": kc.layer(message),
        "messageFont": font_of(message),
        "iconSize": icon["w"],
        "iconPadding": pad(icon_row),
        "iconShadow": drop_shadows(icon),
        "stackedButtonHeight": need(stacked, "Buttons")["children"][0]["h"],
        "stackedSpacing": need(stacked, "Buttons")["layout"]["spacing"],
        "sideButtonHeight": need(side, "Buttons")["children"][0]["h"],
        "sideSpacing": need(side, "Buttons")["layout"]["spacing"],
        "buttonPadding": pad(buttons["primary"])[3],
        "buttonFont": font_of(buttons["primary"]["children"][0]),
        "buttons": {kind: {"fill": kc.layer(b), "label": kc.layer(b["children"][0])}
                    for kind, b in sorted(buttons.items())},
    }


def sheet_looks(kit, kc):
    overlay = kit.component(DIALOG_OVERLAY)["layers"]
    sheet = need(kit.component(SHEET)["layers"], "Window")
    # The room round a sheet's content and between its parts: the kit's small dialog's.
    dialog = kit.component(DIALOG_SMALL)["layers"]
    return {
        "radius": sheet["radius"],
        "padding": pad(dialog),
        "spacing": dialog["layout"]["spacing"],
        "shadow": drop_shadows(sheet),
        # What is behind a sheet is dimmed: black in both appearances.
        "dim": kc.layer(overlay, black="controlShade"),
    }


def notification_looks(kit, kc):
    n = kit.component(NOTIFICATION)["layers"]
    glass = need(n, "Fill + Shadow")
    title, body = need(n, "Title"), need(n, "Description")
    stamp = need(n, "Timestamp")
    return {
        "width": n["w"],
        "radius": glass["radius"],
        "glass": "medium",
        "padding": pad(n),
        "spacing": n["layout"]["spacing"],
        "iconSize": need(n, "App Icon")["w"],
        "title": kc.layer(title),
        "titleFont": font_of(title),
        "body": kc.layer(body),
        "bodyFont": font_of(body),
        "time": kc.layer(stamp),
        "timeFont": font_of(stamp),
        "imageRadius": need(n, "Image")["radius"],
        "endSpacing": need(n, "Right Side")["layout"]["spacing"],
    }


def window_looks(kit, kc):
    looks = {}
    for kind, set_id in sorted(WINDOW_CONTROLS.items()):
        variants = {v["variant"]["Active"]: v["layers"] for v in kit.variants(set_id)}
        on = variants["True"]
        buttons = on["children"]
        looks[kind] = {
            "size": buttons[0]["w"],
            "spacing": on["layout"]["spacing"],
            "padding": pad(on)[3],
            "close": kc.layer(buttons[0]),
            "minimize": kc.layer(buttons[1]),
            "zoom": kc.layer(buttons[2]),
            # WAVEOS_ADDITIONS: each light's own ring, and the grey of a window not in
            # use, as WaveOS draws them; the kit's ring and grey are not (see
            # windowControlCloseRim and windowControlInactive). The ring's width is the kit's.
            "closeRim": [kc.add("windowControlCloseRim", *[WAVEOS_ADDITIONS["windowControlCloseRim"]] * 2,
                                "WAVEOS_ADDITIONS: the close button's ring"), 1],
            "minimizeRim": [kc.add("windowControlMinimizeRim", *[WAVEOS_ADDITIONS["windowControlMinimizeRim"]] * 2,
                                   "WAVEOS_ADDITIONS: the minimise button's ring"), 1],
            "zoomRim": [kc.add("windowControlZoomRim", *[WAVEOS_ADDITIONS["windowControlZoomRim"]] * 2,
                               "WAVEOS_ADDITIONS: the zoom button's ring"), 1],
            "inactive": [kc.add("windowControlInactive", WAVEOS_ADDITIONS["windowControlInactive.light"],
                                WAVEOS_ADDITIONS["windowControlInactive.dark"],
                                "WAVEOS_ADDITIONS: the traffic lights of a window not in use"), 1],
            "inactiveRim": [kc.add("windowControlInactiveRim", WAVEOS_ADDITIONS["windowControlInactiveRim.light"],
                                   WAVEOS_ADDITIONS["windowControlInactiveRim.dark"],
                                   "WAVEOS_ADDITIONS: their ring"), 1],
            "rimWidth": buttons[0]["strokeWeight"],
        }
    looks["mark"] = WINDOW_CONTROL_MARK
    bar = kit.component(TITLE_BAR)["layers"]
    title = need(bar, "Title ")
    subtitle = need(bar, "Subtitle")
    symbol = need(bar, "Symbol")
    looks["titleBar"] = {
        "padding": pad(bar),
        "spacing": bar["layout"]["spacing"],
        "title": kc.layer(title),
        "titleFont": font_of(title),
        "subtitle": kc.layer(subtitle),
        "subtitleFont": font_of(subtitle),
        "titleSpacing": need(bar, "Title")["layout"]["spacing"],
        "symbol": kc.layer(symbol),
        "symbolSpacing": need(bar, "Frame 1")["layout"]["spacing"],
    }
    # WAVEOS_ADDITIONS: the title's own black, and its type over a subtitle: the kit's 15
    # is WaveOS's for a title alone (Files, Settings); with a line under it the
    # title is 13 (Notes, Passwords, Font Book, Dictionary, Console), and its middle and the
    # subtitle's are 14.75 apart, which is no room between their lines (the kit has 2).
    window_title = [kc.add("windowTitle", WAVEOS_ADDITIONS["windowTitle.light"], WAVEOS_ADDITIONS["windowTitle.dark"],
                           "WAVEOS_ADDITIONS: a window's title"), 1]
    looks["titleBar"]["title"] = window_title
    looks["titleBar"]["titleSpacing"] = 0
    looks["titleBar"]["titleFontOverSubtitle"] = dict(looks["titleBar"]["titleFont"], size=13)
    panel = kit.component(UTILITY_PANEL)["layers"]
    frame = need(panel, "Frame")
    ubar = need(panel, "Title Bar")
    utitle = need(ubar, "Title ")
    looks["utilityPanel"] = {
        "radius": panel["radius"],
        "fill": "windowBackground",
        "shadow": drop_shadows(panel),
        "titleBarHeight": ubar["h"],
        "controlsInset": need(ubar, "Window Controls")["x"] - ubar["x"],
        "title": kc.layer(utitle),
        "titleFont": font_of(utitle),
        "divider": kc.stroke(frame),
    }
    # The toolbar, from the kit's example window.
    example = kit.component(FORM_EXAMPLE)["layers"]
    toolbar = need(example, "Toolbar")
    looks["toolbar"] = {
        "padding": pad(toolbar),
        "spacing": toolbar["layout"]["spacing"],
        "height": toolbar["h"],
        "title": window_title,
        "titleFont": font_of(need(toolbar, "Title ")),
    }
    # A toolbar button on glass of its own (Window/Button), and buttons in a glass group
    # (Window/Button Group of _Buttons), at the kit's two sizes.
    # WAVEOS_ADDITIONS: a usable toolbar symbol is the kit's vibrant primary label, which
    # comes out near black (26 on white); WaveOS draws it lighter (see toolbarSymbol).
    def toolbar_symbol(layer):
        tint = kc.layer(layer)
        if tint[0] != "labelsVibrantPrimaryAlpha":
            return tint
        return [kc.add("toolbarSymbol", WAVEOS_ADDITIONS["toolbarSymbol.light"], WAVEOS_ADDITIONS["toolbarSymbol.dark"],
                       "WAVEOS_ADDITIONS: a toolbar button's symbol"), tint[1]]

    buttons = {}
    for v in kit.variants(WINDOW_BUTTON):
        p = v["variant"]
        root = v["layers"]
        glass = need(root, "Liquid Wave")
        symbol = need(root, "Symbol")
        key = f"{p['Size'].lower()}.{STATES[p['State']]}"
        buttons[key] = {
            "height": root["h"], "width": root["w"], "padding": pad(root),
            "symbol": toolbar_symbol(symbol), "symbolFont": font_of(symbol),
            "fill": kc.fill_or_none(glass),
        }
    looks["toolbarButtons"] = dict(sorted(buttons.items()))
    grouped = {}
    for size, set_id in sorted(GROUP_BUTTONS.items()):
        for v in kit.variants(set_id):
            root = v["layers"]
            symbol = need(root, "Symbol")
            grouped[f"{size}.{v['variant']['State'].lower()}"] = {
                "width": root["w"], "height": root["h"], "padding": pad(root), "radius": root["radius"],
                "symbol": toolbar_symbol(symbol), "symbolFont": font_of(symbol),
                "fill": kc.fill_or_none(root),
            }
    looks["groupButtons"] = dict(sorted(grouped.items()))
    groups = {}
    for v in kit.variants(BUTTON_GROUP):
        if v["variant"]["Buttons"] != "2":
            continue
        root = v["layers"]
        size = v["variant"]["Size"].lower()
        # WAVEOS_ADDITIONS: on the 36-point capsule WaveOS's buttons are 36 to 37 apart
        # (Files's Back and Forward, a capsule 73 wide; its Share, Tags and More, 110), the
        # kit's 34: 6 between buttons of 30.
        groups[size] = {"padding": pad(root), "spacing": 6 if size == "xl" else root["layout"]["spacing"],
                        # WAVEOS_ADDITIONS: the hairline WaveOS draws between Back and
                        # Forward on their capsule, which the kit has not (see GROUP_DIVIDER).
                        "divider": GROUP_DIVIDER["colour"], "dividerWidth": GROUP_DIVIDER["width"],
                        "dividerHeight": GROUP_DIVIDER["height"][size]}
    looks["buttonGroups"] = dict(sorted(groups.items()))
    return looks


def sidebar_looks(kit, kc):
    looks = {}
    for v in kit.variants(SIDEBAR_ITEM):
        p = v["variant"]
        root = v["layers"]
        frame = root["children"][0]
        label = need(frame, "Label")
        detail = need(frame, "Number")
        lead = need(frame, "Symbol") if p["Type"] == "Symbol" else need(frame, "Image Placeholder")
        key = f"{p['Size'].lower()}.{p['Type'].lower()}.{p['State'].lower()}"
        looks[key] = {
            "height": root["h"],
            "inset": pad(root)[3],
            "radius": frame["radius"],
            "padding": pad(frame),
            "spacing": frame["layout"]["spacing"],
            "fill": kc.fill_or_none(frame),
            "opacity": frame.get("opacity", 1),
            "label": kc.layer(label),
            "font": font_of(label),
            "symbol": kc.layer(lead) if p["Type"] == "Symbol" else None,
            "iconSize": lead["w"] if p["Type"] == "Image" else lead["h"],
            "detail": kc.layer(detail),
        }
    folders = {}
    for v in kit.variants(SIDEBAR_FOLDER):
        p = v["variant"]
        if p["Type"] != "Folder" or p["Level"] not in ("0", "1") or p["State"] != "Default":
            continue
        frame = v["layers"]["children"][0]
        folders[(p["Size"].lower(), p["Level"])] = frame
    for size in ("small", "medium", "large"):
        zero, one = folders[(size, "0")], folders[(size, "1")]
        disclosure = need(zero, "Disclosure")
        looks[f"{size}.folder"] = {
            "padding": pad(zero),
            "spacing": zero["layout"]["spacing"],
            # Each level further in moves the row's content this far.
            "indent": pad(one)[3] - pad(zero)[3],
            "disclosureWidth": disclosure["w"],
            "disclosure": kc.layer(need(disclosure, "Symbol")),
            "disclosureFont": font_of(need(disclosure, "Symbol")),
        }
    for v in kit.variants(SIDEBAR_HEADER):
        root = v["layers"]
        title = need(root, "Section")
        detail = need(root, "Detail")
        disclosure = need(root, "Disclosure")
        looks[f"{v['variant']['Size'].lower()}.header"] = {
            "height": root["h"],
            "padding": pad(root),
            "title": kc.layer(title),
            "titleFont": font_of(title),
            "detail": kc.layer(detail),
            "detailFont": font_of(detail),
            "disclosureWidth": disclosure["w"],
            "disclosure": kc.layer(need(disclosure, "Symbol")),
            "disclosureFont": font_of(need(disclosure, "Symbol")),
        }
    # WAVEOS_ADDITIONS: Files's sidebar rows and headings (Files at 2x): a row 32 high,
    # its pill 10 in from the glass and 30 high, its 20-point symbol 19 in, its name 46
    # in and in 0.93 of the label
    # colour (0.78 for the symbol, 0.51 and 0.45 in a window not in use); a heading 32 high,
    # its 11-point bold text 16 in with its middle 23.5 down, in 0.58 (0.31 not in use).
    # The kit's own figures are a little different in each; Files's are the design
    # system's, and apps that WaveOS draws differently say so in their own files.
    for state in ("default", "disabled", "selected"):
        look = looks[f"medium.symbol.{state}"]
        look["height"] = 32
        look["inset"] = 10
        look["padding"] = [8, 10, 8, 9]
        look["spacing"] = 7
        look["iconSize"] = 20
        # The kit's symbols are 16 at every size, so that a Large sidebar's would be smaller
        # than a Medium one's; WaveOS's are 16, 20 and 24.
        looks[f"large.symbol.{state}"]["iconSize"] = 24
    # What is the same at every size, measured on WaveOS's own apps at 2x:
    # a row's name and symbol in black at 90% (24-25 on 249 in
    # Files, Music and the Store), which is the kit's vibrant primary label; the count
    # at the end at 26% (Notes, Reminders), the kit's own vibrant tertiary, left as it is;
    # the chosen row's pill, which fills its row, black at 4% (Files 249 to 239, Photos
    # 244 to 234, Music 247 to 237).
    for size in ("small", "medium", "large"):
        for kind in ("symbol", "image"):
            looks[f"{size}.{kind}.default"]["label"] = ["labelsVibrantPrimaryAlpha", 1]
            looks[f"{size}.{kind}.selected"]["fill"] = ["controlFill", 0.04]
        looks[f"{size}.symbol.default"]["symbol"] = ["labelsVibrantPrimaryAlpha", 1]
        # A heading: black at 51% (121 on 249) in Files, Photos, Music, Contacts and
        # Calendar, the kit's secondary label.
        looks[f"{size}.header"]["title"] = ["labelsSecondary", 1]
    looks["medium.symbol.selected"]["label"] = ["accentLabel", 1]
    # The fainter kind WaveOS draws in some of its apps: the pill at 2% (Store 249 to
    # 244, Reminders 248 to 243, Calendar 249 to 245, Contacts and Notes 249 to 243), and
    # the headings at 26% (Notes, Reminders, Passwords: 185 on 249).
    looks["faint"] = {"fill": ["controlFill", 0.02], "title": ["labelsTertiary", 1]}
    looks["medium.header"]["height"] = 32
    looks["medium.header"]["padding"] = [16.5, 12, 1.5, 16]
    looks["medium.header"]["detail"] = ["labelsPrimary", 0.45]

    # The sidebar's own panel: glass floating inside the window, from the kit's example.
    example = kit.component(FORM_EXAMPLE)["layers"]
    side = need(example, "Sidebar")
    panel = need(side, "Fill + Shadow")
    content = need(side, "Frame")
    controls = need(content, "Window Controls")
    looks["panel"] = {
        "width": side["w"],
        "margin": pad(side)[0],
        "radius": panel["radius"],
        "glass": "medium",
        # WAVEOS_ADDITIONS: the glass WaveOS draws there (sidebarGlass), how much the
        # colour of what is behind it is strengthened, [Light, Dark] (see sidebarGlass),
        # and its flat fill in a window not in use.
        "fill": ["sidebarGlass", 1],
        "saturation": [3.4, 1.6],
        "inactiveFill": ["sidebarGlassInactive", 1],
        # The shadow it casts on the window round it (the same in Files, Notes, Contacts,
        # Dictionary and Settings): at its right edge 4.5% of black, 3.1% at 7 points, 1.2% at 19, gone by 35; 3% over
        # its top and 10% under its foot, so it falls downwards.
        "shadow": [{"x": 0, "y": 10, "blur": 32, "spread": 0, "color": "#0000001A", "inner": False}],
        "padding": pad(content),
        "controlsHeight": controls["h"],
        # Where the traffic lights are in the row the panel keeps for them.
        "controlsInset": [c for c in controls["children"] if c["name"] == "Window Controls"][0]["x"] - controls["x"],
    }
    # WAVEOS_ADDITIONS: a selected item's symbol in a window not in use.
    looks["inactiveSymbol"] = [SIDEBAR_INACTIVE_SYMBOL, 1]
    return dict(sorted(looks.items()))


LIST_BACKGROUNDS = {"None": "none", "Selected": "selected", "Selected Inactive": "selectedInactive",
                    "Alternating Gray": "alternating"}


def list_looks(kit, kc):
    looks = {}
    for v in kit.variants(LIST_PRIMARY):
        p = v["variant"]
        if p["Level"] not in ("0", "1"):
            continue
        frame = v["layers"]["children"][0]
        label = need(frame, "Label")
        key = f"{LIST_BACKGROUNDS[p['BG']]}"
        entry = looks.setdefault(key, {})
        entry["fill"] = kc.fill_or_none(frame)
        entry["label"] = kc.layer(label)
        if p["Type"] == "Folder":
            entry["disclosure"] = kc.layer(frame["children"][0])
    rows = {(v["variant"]["Type"], v["variant"]["Level"], v["variant"]["BG"]): v["layers"] for v in kit.variants(LIST_PRIMARY)}
    file0 = rows[("File", "0", "None")]
    folder1 = rows[("Folder", "1", "None")]
    folder0 = rows[("Folder", "0", "None")]
    frame0 = file0["children"][0]
    disclosure = folder1["children"][0]["children"][0]
    selected = rows[("File", "0", "Selected")]["children"][0]
    secondary = {v["variant"]["BG"]: v["layers"] for v in kit.variants(LIST_SECONDARY) if v["variant"]["Last Column"] == "False"}
    for bg, root in secondary.items():
        cell = root["children"][0]
        looks[LIST_BACKGROUNDS[bg]]["secondaryLabel"] = kc.layer(need(cell, "Label"))
    last = [v["layers"] for v in kit.variants(LIST_SECONDARY)
            if v["variant"]["Last Column"] == "True" and v["variant"]["BG"] == "None"][0]
    looks["row"] = {
        "height": file0["h"],
        "inset": pad(file0)[3],
        "trailingInset": pad(last)[1],
        "radius": selected["radius"][0],
        "padding": pad(frame0),
        "spacing": frame0["layout"]["spacing"],
        "iconSize": need(frame0, "Document Icon")["w"],
        "font": font_of(need(frame0, "Label")),
        # A folder's content starts further in by its disclosure; each level by as much.
        "folderPadding": pad(folder0["children"][0])[3],
        "indent": pad(folder1["children"][0])[3] - pad(folder0["children"][0])[3],
        "disclosureWidth": disclosure["w"],
        "disclosureFont": font_of(disclosure),
        "cellPadding": pad(secondary["None"]["children"][0])[3],
    }
    headers = {}
    for v in kit.variants(COLUMN_HEADER):
        p = v["variant"]
        root = v["layers"]
        inner = root["children"][0]
        label = need(inner, "Label")
        arrows = [c for c in inner["children"] if c["name"] != "Label"]
        key = f"{p['Column'].lower()}.{'selected' if p['Selected'] == 'True' else 'plain'}"
        headers[key] = {
            "height": root["h"],
            "padding": pad(root),
            "labelPadding": pad(inner),
            "label": kc.layer(label),
            "font": font_of(label),
            "border": kc.stroke(root),
            "divider": kc.stroke(inner) if inner.get("strokes") else None,
            "sort": kc.layer(arrows[0]) if arrows else None,
            "sortFont": font_of(arrows[0]) if arrows else None,
            "sortWidth": arrows[0]["w"] if arrows else 0,
        }
    looks["columnHeader"] = dict(sorted(headers.items()))
    title = kit.component(GROUP_TITLE)["layers"]
    looks["groupTitle"] = {"padding": pad(title), "label": kc.layer(title["children"][0]),
                           "font": font_of(title["children"][0])}
    return dict(sorted(looks.items()))


def form_looks(kit, kc):
    example = kit.component(FORM_EXAMPLE)["layers"]
    area = need(example, "Content Area")
    group = need(area, "Form Group")
    row = need(group, "Row")
    rows = [r for g in area["children"] for r in g.get("children", []) if r["name"] == "Row"]
    box = kit.component(GROUP_BOX)["layers"]
    leading = {v["variant"]["Content"]: v["layers"] for v in kit.variants(LEADING_ACCESSORIES)}
    words = leading["Title and Subtitle"]
    title, subtitle = need(words, "Title"), need(words, "Subtitle")
    trailing = {v["variant"]["Type"]: v["layers"] for v in kit.variants(TRAILING_ACCESSORIES)}
    detail = trailing["Detail Disclosure"]
    chevron = [c for c in detail["children"] if c["name"] != "Label"][0]
    form_chevron = {v["variant"]["Disclosed"]: v["layers"] for v in kit.variants(FORM_CHEVRON)}
    icons = {}
    for size, set_id in sorted(ACCESSORY_ICONS.items()):
        tiles = {v["variant"]["Color"]: v["layers"] for v in kit.variants(set_id)}
        blue = tiles["Blue"]
        gloss = [f for f in blue["fills"] if f["type"] == "GRADIENT_LINEAR"][0]
        icons[size] = {"size": blue["w"], "radius": blue["radius"],
                       "symbolFont": font_of(blue["children"][0]),
                       "symbol": kc.layer(blue["children"][0]),
                       # White from the top, fading out to the bottom, over the colour.
                       "gloss": [alpha(s["hex"]) * gloss.get("opacity", 1) for s in gloss["stops"]],
                       "shadow": [s for s in drop_shadows(blue) if not s["inner"]]}
    small_tile = leading["Checkbox + Small Icon"]
    return {
        "contentPadding": pad(area),
        "sectionSpacing": area["layout"]["spacing"],
        "groupRadius": group["radius"],
        "groupFill": kc.layer(group),
        "groupPadding": pad(group),
        "rowHeight": row["h"],
        "rowPadding": pad(row),
        # A row taller than one line (a list of radio buttons) has more room above and below.
        "tallRowPadding": max((pad(r) for r in rows), key=lambda p: p[0]),
        "rowSpacing": row["layout"]["spacing"],
        "divider": kc.stroke(row),
        "dividerWidth": row["strokeWeight"],
        "title": kc.layer(title),
        "titleFont": font_of(title),
        "subtitle": kc.layer(subtitle),
        "subtitleFont": font_of(subtitle),
        "titleSpacing": words["layout"]["spacing"],
        # WAVEOS_ADDITIONS: from the icon's tile to the name 10 (Settings' Privacy,
        # Accessibility, Notifications and Network), the kit's 8;
        # with a checkbox before the tile (Menu Bar) 6, and 8 from the checkbox to the tile.
        "leadingSpacing": 10,
        "checkedSpacing": 6,
        "checkboxSpacing": small_tile["layout"]["spacing"],
        "detail": kc.layer(need(trailing["Label"], "Label")),
        "detailFont": font_of(need(trailing["Label"], "Label")),
        "trailingSpacing": detail["layout"]["spacing"],
        "detailChevron": kc.layer(chevron),
        "detailChevronFont": font_of(chevron),
        "chevron": kc.layer(form_chevron["False"]["children"][0]),
        "chevronFont": font_of(form_chevron["False"]["children"][0]),
        "chevronWidth": form_chevron["False"]["w"],
        "icons": icons,
        # The group box on its own (Boxes / Group Box): fainter than a form's group by
        # its layer's opacity.
        "boxRadius": box["radius"],
        "boxFill": kc.layer(box),
    }


def container_looks(kit, tokens, colours):
    """Every container's look, as {table name: table}, adding the colours they use that
    the palette does not have yet."""
    kc = KitColours(tokens, colours)
    looks = {"liquidGlassLooks": glass_looks(kit, kc)}
    looks.update({
        "menuLooks": menu_looks(kit, kc),
        "popoverLooks": popover_looks(kit, kc),
        "toolTipLooks": tooltip_looks(kit, kc),
        "alertLooks": alert_looks(kit, kc),
        "sheetLooks": sheet_looks(kit, kc),
        "notificationLooks": notification_looks(kit, kc),
        "windowLooks": window_looks(kit, kc),
        "sidebarLooks": sidebar_looks(kit, kc),
        "listLooks": list_looks(kit, kc),
        "formLooks": form_looks(kit, kc),
    })
    # Every colour a look names has to be in the palette.
    def check(value, where):
        if isinstance(value, dict):
            for k, v in value.items():
                check(v, f"{where}.{k}")
        elif isinstance(value, list) and len(value) == 2 and isinstance(value[0], str) and \
                isinstance(value[1], (int, float)) and not isinstance(value[1], bool):
            if value[0] not in colours and value[0] not in ("accent", "accentLabel"):
                fail(f"{where} uses {value[0]}, which is not a colour of the palette")
        elif isinstance(value, list):
            for i, v in enumerate(value):
                check(v, f"{where}[{i}]")
    for name, table in looks.items():
        check(table, name)
    return looks


def container_value(value):
    """qml_value(), and null for what a look does not have (an item with no highlight)."""
    if value is None:
        return "null"
    if isinstance(value, list):
        return "[" + ", ".join(container_value(v) for v in value) + "]"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"{json.dumps(k)}: {container_value(v)}" for k, v in value.items()) + " }"
    return qml_value(value)


def with_containers(tokens_text, containers):
    """Tokens.qml with the containers' tables added at its end."""
    end = tokens_text.rstrip().rfind("}")
    lines = ["",
             "    // How each container looks: menus, popovers, tool tips, alerts, sheets,",
             "    // notifications, window chrome and toolbars, sidebars, lists, forms, and the",
             "    // Liquid Wave they are made of, read from the kit. A colour is [name in Palette,",
             "    // opacity]; a font is {size, weight, lineHeight, tracking}; padding is [top, right,",
             "    // bottom, left].",
             ]
    for name, table in containers.items():
        lines.append(f"    readonly property var {name}: ({{")
        items = list(table.items())
        for i, (key, value) in enumerate(items):
            lines.append(f"        {json.dumps(key)}: {container_value(value)}{',' if i < len(items) - 1 else ''}")
        lines.append("    })")
    return tokens_text[:end].rstrip("\n") + "\n" + "\n".join(lines) + "\n}\n"


# ------------------------------------------------------ controls (second set)
#
# Pop-up and pull-down buttons, combo box, text and search fields, steppers, segmented
# controls, sliders and the dial, progress bars and circles, scroll bars, disclosure
# controls, the help button and the colour well. Everything is read by
# second_set_controls(), called from one place in main(), and written at the end of
# Tokens.qml by with_second_set() (not into tokens.h, whose ControlLook is the first set's
# shape).

POP_UP_BUTTON = "121:11978"
PULL_DOWN_BUTTON = "202:2935"
POP_UP_WITH_MENU = "121:12027"
TOOLBAR_POP_UP = "641:1685"
TOOLBAR_PULL_DOWN = "641:1584"
COMBO_BOX = "121:11951"
INPUT_FIELDS = "479:5336"
SEARCH_FIELDS = "480:781"
TEXT_FIELD = "121:12220"
SEARCH_FIELD = "480:760"
SEARCH_CLEAR = "480:1042"
SEARCH_GLASS = "480:1029"
TOOLBAR_SEARCH = "177:10807"
STEPPERS = {"noField": "121:12079", "insideField": "540:1629", "outsideField": "540:4659",
            "form": "706:5111"}
SEGMENTED_CONTROL = "121:12394"
SEGMENT = "498:4493"
TOOLBAR_SEGMENTED = "121:11848"
TOOLBAR_SEGMENT_BUTTONS = GROUP_BUTTONS
SLIDER = "121:12408"
SLIDER_CENTRED = "533:3289"
SLIDER_KNOB = "510:9967"
TRACK_FILLED = "512:2962"
TRACK_UNFILLED = "512:3070"
TRACK_FILLED_CENTRED = "532:19504"
TRACK_UNFILLED_CENTRED = "533:7638"
DIAL = "121:12063"
PROGRESS_BAR = "121:12208"
PROGRESS_BAR_INDETERMINATE = "488:144"
PROGRESS_CIRCLE = "121:12175"
SCROLLBAR = "497:6481"
DISCLOSURE_BUTTON = "121:12049"
DISCLOSURE_FOLDER = SIDEBAR_DISCLOSURE
DISCLOSURE_HEADER = "656:2231"
HELP_BUTTON = "121:12071"
COLOR_WELL = "121:12520"

# The kit's symbols, by code point, as the names the controls draw them by (Glyph.qml
# draws each itself; the kit's symbol font is not used).
SYMBOLS = {0x10018F: "chevronUpDown", 0x100188: "chevronDown", 0x100187: "chevronUp",
           0x10018A: "chevronRight", 0x1002AB: "magnifier", 0x100061: "clear", 0x10014D: "help"}

# How the symbols the kit uses are drawn without its symbol font (Glyph.qml, and C++ that
# draws the same, from tokens.h): not in the kit, which sets them as type. Matched to the
# kit's renders of them. All are fractions of the symbol's point size.
GLYPH_GEOMETRY = {
    # How thick a stroke is, by weight: [lowest weight, fraction], heaviest first.
    "stroke": [[800, 0.19], [700, 0.17], [600, 0.15], [500, 0.13], [400, 0.11], [0, 0.09]],
    # The box a symbol's centre line runs in: [width, height].
    "box": {"chevronDown": [0.73, 0.38], "chevronUp": [0.73, 0.38], "chevronLeft": [0.38, 0.73],
            "chevronRight": [0.38, 0.73], "chevronUpDown": [0.65, 0.92], "magnifier": [0.94, 0.94],
            "clear": [0.94, 0.94], "help": [0.6, 1]},
    # Each chevron of chevronUpDown is this much of its height tall.
    "upDownArm": 0.36,
    # The magnifying glass's ring: its radius, of the box's width.
    "magnifierRadius": 0.36,
    # The cross cut out of the clear button: its size of the disc, its stroke of the size.
    "clearCross": 0.34,
    "clearStroke": 0.11,
    # The marks drawn in a square (check, dash, the traffic lights' marks, info, more):
    # their strokes are the rule above, for the square's side, at this much.
    "markStroke": 0.7,
    # Their lines, as polylines through points of the square (0 to 1); the check through
    # the points of the kit's checkmark, as CheckBox draws it.
    "markLines": {"check": [[[0.16, 0.55], [0.4, 0.82], [0.84, 0.18]]], "dash": [[[0.22, 0.5], [0.78, 0.5]]],
                  "close": [[[0.25, 0.25], [0.75, 0.75]], [[0.75, 0.25], [0.25, 0.75]]],
                  "minimize": [[[0.2, 0.5], [0.8, 0.5]]], "info": [[[0.5, 0.46], [0.5, 0.74]]]},
    # Their filled shapes: polygons (zoom: two arrowheads, WaveOS's mark) and round dots
    # [x, y, radius].
    "markShapes": {"zoom": [[[0.22, 0.22], [0.66, 0.22], [0.22, 0.66]], [[0.78, 0.78], [0.34, 0.78], [0.78, 0.34]]]},
    "markDots": {"info": [[0.5, 0.31, 0.06]], "more": [[0.2, 0.5, 0.075], [0.5, 0.5, 0.075], [0.8, 0.5, 0.075]]},
    # The info mark's ring: its size of the square, its stroke of the marks' stroke.
    "infoRing": 0.86,
    "infoRingStroke": 0.8,
}

# What the second set needs that the kit does not give. Used where the kit's value would
# be, and marked where written out.
SECOND_SET_ADDITIONS = {
    # A field (text, search, combo box, stepper) is filled white in the kit, which has no
    # dark fields. In Dark, a faint wash of white: the kit's own Fills - Opaque/Tertiary in
    # Dark, which is what WaveOS's dark field is.
    "fieldFill.light": "#FFFFFFFF",
    "fieldFill.dark": "#FFFFFF0D",
    # The search field's magnifying glass is unbound black in the kit, in both appearances;
    # in Dark it is white, as everything black on a control is.
    "glyphBlack.light": "#000000FF",
    "glyphBlack.dark": "#FFFFFFFF",
    # The help button is a white disc with a shadow, 20 across, in the kit (a legacy
    # component, light only). WaveOS's is a push button's backing: a flat disc 24 across,
    # black at 7.5% (236 on white), and so in Dark white at as much.
    "helpButtonFill.light": "#00000013",
    "helpButtonFill.dark": "#FFFFFF13",
    # The line round a window and the bright rim of glass. The kit draws both in white
    # (a window's inner shadow, white at 20% in Dark; the glass's specular light), which
    # in Dark reads as a white border round everything: there WaveOS draws them dark grey.
    # In Light the rim stays the kit's white.
    "edge.light": "#FFFFFFFF",
    "edge.dark": "#3A3A3CFF",
    # The kit has no motion. How long the indeterminate bar's sweep takes across and back
    # (the kit draws it as six stills, there and back), and one turn of the indeterminate
    # circle.
    "progressSweepDuration": 1600,
    "progressSpinDuration": 1000,
}


def parent_of(layer, name):
    """The layer that has a child called `name`, at any depth under `layer`."""
    if child(layer, name) is not None:
        return layer
    for c in layer.get("children", []):
        found = parent_of(c, name)
        if found is not None:
            return found
    return None


def texts(layer):
    out = [layer] if layer["type"] == "TEXT" else []
    for c in layer.get("children", []):
        out += texts(c)
    return out


def symbol(layer):
    """The name a glyph layer (one symbol character) is drawn by."""
    chars = layer["text"]["chars"].encode("utf-16", "surrogatepass").decode("utf-16")
    if len(chars) != 1 or ord(chars) not in SYMBOLS:
        fail(f"unknown symbol {chars!r} on {layer['name']!r}")
    return SYMBOLS[ord(chars)]


class Inks:
    """Names the colour of a layer whose paint is not bound to a variable, as the kit's
    own colours would: by its fill style's Light/Dark pair when it has one, else by the
    Labels colour of the same value; plain black at some opacity is a control's fill (as
    in bezel()), opaque black a glyph's, white Labels/White."""

    def __init__(self, tokens, variables):
        self.variables = variables
        self.pairs = {}
        for name, var in variables.items():
            if var.get("deleted") or var["type"] != "COLOR":
                continue
            self.pairs.setdefault((var["values"]["Light"], var["values"]["Dark"]), "Appearance/" + name)
        self.styles = tokens["fillStylesLightDark"]

    def __call__(self, layer, opacity=1.0):
        fills = [f for f in layer.get("fills", []) if f.get("type") == "SOLID" and f.get("blend") is None]
        if len(fills) != 1:
            fail(f"layer {layer['name']!r} has {len(fills)} plain paints, expected one")
        f = fills[0]
        if "var" in f:
            name, o = paint({**layer, "fills": [f], "strokes": []})
            return name, o * opacity
        opacity *= layer.get("opacity", 1)
        style = self.styles.get(layer.get("fillStyle", ""))
        if style:
            pair = (style["light"][0]["hex"], style["dark"][0]["hex"])
            if pair in self.pairs:
                var = self.pairs[pair]
                return colour_name(var), opacity * alpha(f["hex"]) / alpha(pair[0])
        if f["hex"] == "#FFFFFFFF":
            return "labelsWhite", opacity
        if f["hex"] == "#000000FF":
            return "glyphBlack", opacity
        for name, var in sorted(self.variables.items()):
            if name.startswith("Labels/") and var["values"]["Light"] == f["hex"]:
                return colour_name("Appearance/" + name), opacity
        if f["hex"].startswith("#000000"):
            return "controlFill", opacity * alpha(f["hex"])
        fail(f"unbound colour {f['hex']} on {layer['name']!r}")


def state_of(p, *names):
    for n in names:
        if n in p:
            return p[n]
    fail(f"no state in {p}")


def glyph_look(layer, inks, prefix="glyph"):
    colour, opacity = inks(layer)
    return {prefix: symbol(layer), prefix + "Color": colour, prefix + "Opacity": opacity}


def pop_up_looks(kit, inks):
    """The pop-up and pull-down buttons: a push button's backing, the label, and the
    indicator (the double chevron, or one chevron down) in a square at the end."""
    looks = {}
    for kind, set_id in (("popUp", POP_UP_BUTTON), ("pullDown", PULL_DOWN_BUTTON)):
        for v in kit.variants(set_id):
            root = v["layers"]
            layers, opacity = bezel(child(root, "BG"))
            label, indicator = [t for t in root["children"] if t["type"] == "TEXT"]
            look = {"bezel": layers, "bezelOpacity": opacity}
            look["label"], look["labelOpacity"] = inks(label)
            look.update(glyph_look(indicator, inks, "indicator"))
            looks[f"{kind}.{STATES[v['variant']['State']]}"] = look
    return dict(sorted(looks.items()))


def toolbar_looks(kit, inks):
    """The window's (toolbar) pop-up and pull-down buttons: on the toolbar's glass, with
    vibrant labels; pressed, a vibrant fill under the glass."""
    looks, sizes = {}, {}
    for kind, set_id in (("popUp", TOOLBAR_POP_UP), ("pullDown", TOOLBAR_PULL_DOWN)):
        for v in kit.variants(set_id):
            p = v["variant"]
            root = v["layers"]
            glass = child(root, "Liquid Wave")
            look = {"pressed": "", "pressedOpacity": 0}
            if glass.get("fills"):
                look["pressed"], look["pressedOpacity"] = inks(glass)
            label = child(root, "Label") or child(root, "Symbol")
            indicator = child(root, "Indicator")
            look["label"], look["labelOpacity"] = inks(label)
            look.update(glyph_look(indicator, inks, "indicator"))
            size = p["Size"].lower()
            looks[f"{kind}.{STATES[p['State']]}"] = look
            if p["State"] == "Idle":
                pad = root["layout"]["padding"]
                sizes[f"{kind}.{size}"] = {
                    "height": root["h"], "paddingLeft": pad[3], "paddingRight": pad[1],
                    "spacing": root["layout"]["spacing"], "labelSize": label["text"]["size"],
                    "labelWeight": label["text"]["weight"], "lineHeight": label["text"]["lineHeight"],
                    "indicatorSize": indicator["text"]["size"], "indicatorWeight": indicator["text"]["weight"],
                    "indicatorWidth": indicator["w"],
                }
    return dict(sorted(looks.items())), dict(sorted(sizes.items()))


def field_looks(kit, set_id):
    """A field's backing (_Input Fields, _Search Fields; Content Area): its fill, the one
    point ring outside it (a shadow spread by 1 in the kit), and whether it has the focus
    ring."""
    looks = {}
    for v in kit.variants(set_id):
        p = v["variant"]
        if p["Context"] != "Content Area":
            continue
        root = v["layers"]
        border = child(root, "Border")
        fill = child(root, "Fill")
        ring = [e for e in border["effects"] if e["type"] == "DROP_SHADOW" and e.get("spread", 0) > 0][0]
        if not ring["hex"].startswith("#000000"):
            fail(f"a field's ring is not black: {ring['hex']}")
        looks[STATES.get(p["State"], p["State"].lower())] = {
            "fill": "fieldFill" if fill is not None else "",
            "fillOpacity": fill.get("opacity", 1) if fill is not None else 0,
            "ring": "controlFill", "ringOpacity": alpha(ring["hex"]), "ringWidth": ring["spread"],
            "focused": child(root, "Focus Ring Thick") is not None,
        }
    return dict(sorted(looks.items()))


def text_field_looks(kit, inks):
    """The text in a field, by state, and the insertion point."""
    looks = {}
    for v in kit.variants(TEXT_FIELD):
        p = v["variant"]
        if p["Text"] != "True":
            continue
        root = v["layers"]
        text = find(root, "Placeholder")
        look = {}
        look["text"], look["textOpacity"] = inks(text)
        cursor = find(root, "Cursor")
        if cursor is not None:
            look["cursor"], look["cursorOpacity"] = inks(cursor)
            look["cursorWidth"] = cursor["w"]
        looks[STATES.get(p["State"], p["State"].lower())] = look
    return dict(sorted(looks.items()))


def search_field_looks(kit, inks):
    looks = {}
    for v in kit.variants(SEARCH_FIELD):
        p = v["variant"]
        if p["Text"] != "True":
            continue
        root = v["layers"]
        glass = texts(child(root, "Magnifying Glass"))[0]
        look = glyph_look(glass, inks, "magnifier")
        text = find(root, "Search")
        look["text"], look["textOpacity"] = inks(text)
        look["textX"] = text["x"]
        looks[STATES.get(p["State"], p["State"].lower())] = look
    for v in kit.variants(SEARCH_CLEAR):
        clear = texts(v["layers"])[0]
        looks["clear." + STATES[v["variant"]["State"]]] = glyph_look(clear, inks, "clear")
    # The placeholder: the toolbar search field is the kit's only one with a placeholder
    # apart from its value, and gives it the vibrant secondary colour; disabled, tertiary.
    for v in kit.variants(TOOLBAR_SEARCH):
        p = v["variant"]
        if p["Size"] != "Medium" or p["State"] not in ("Placeholder", "Placeholder + Disabled"):
            continue
        label = child(v["layers"], "Search Label")
        key = "placeholder" + (".disabled" if "Disabled" in p["State"] else ".idle")
        looks[key] = dict(zip(("text", "textOpacity"), inks(label)))
    return dict(sorted(looks.items()))


def toolbar_search(kit, inks):
    """The toolbar's search field, on glass: its text and magnifying glass in each of the
    kit's states (placeholder, value, each disabled; typing; focused, empty), and its
    measurements at its two sizes."""
    sizes, looks = {}, {}
    for v in kit.variants(TOOLBAR_SEARCH):
        p = v["variant"]
        root = v["layers"]
        label = find(root, "Search Label")
        sym = child(root, "Symbol")
        look = {"text": "", "textOpacity": 0}
        if label is not None:
            look["text"], look["textOpacity"] = inks(label)
        look["magnifierColor"], look["magnifierOpacity"] = inks(sym)
        look["focused"] = child(root, "Focus Ring Thick") is not None
        looks[camel(p["State"])] = look
        if p["State"] == "Placeholder":
            pad = root["layout"]["padding"]
            sizes[p["Size"].lower()] = {"height": root["h"], "padding": pad[3], "spacing": root["layout"]["spacing"],
                                        "glyphSize": sym["w"], "width": root["w"]}
    return dict(sorted(looks.items())), dict(sorted(sizes.items()))


def combo_box_looks(kit, inks):
    looks = {}
    states = {"Idle": "idle", "Button Clicked": "buttonClicked", "Disabled": "disabled", "Field Clicked": "fieldClicked"}
    for v in kit.variants(COMBO_BOX):
        root = v["layers"]
        field = child(root, "Text Field")
        button = child(root, "Combo Box Button")
        layers, opacity = bezel(child(button, "Button BG"))
        look = {"field": "focused" if find(field, "Focus Ring Thick") else
                ("disabled" if child(child(field, "BG"), "Fill").get("opacity", 1) < 1 else "idle"),
                "button": layers, "buttonOpacity": opacity}
        look.update(glyph_look(child(button, "Label"), inks, "chevron"))
        look["text"], look["textOpacity"] = inks(find(field, "Placeholder"))
        looks[states[v["variant"]["State"]]] = look
    return dict(sorted(looks.items()))


STEPPER_STATES = {"Default": "idle", "Disabled": "disabled", "Clicked - Up": "upClicked",
                  "Clicked - Down": "downClicked", "Focused": "focused"}


def stepper_looks(kit, inks):
    """Every stepper: the two halves' backings, the line between them and the chevrons;
    for those with a field, the field's state."""
    looks = {}
    for kind, set_id in sorted(STEPPERS.items()):
        for v in kit.variants(set_id):
            p = v["variant"]
            root = v["layers"]
            # The two halves' backings, top first. One variant has its top half under
            # another name, so they are taken by where they are; the form stepper at
            # rest has none (the field is its backing).
            frame = parent_of(root, "BG - Bottom")
            halves = sorted((c for c in frame["children"] if c["type"] == "INSTANCE"), key=lambda c: c["y"])                 if frame is not None else [None, None]
            top, top_opacity = bezel(halves[0])
            bottom, bottom_opacity = bezel(halves[-1])
            sep_colour, sep_opacity = inks(find(root, "Separator") if find(root, "Separator")["type"] != "FRAME"
                                           else find(find(root, "Separator"), "Separator"))
            up, down = [t for t in texts(root) if t["name"] != "Text"][-2:]
            look = {"up": top, "upOpacity": top_opacity, "down": bottom, "downOpacity": bottom_opacity,
                    "separator": sep_colour, "separatorOpacity": sep_opacity}
            look["chevronColor"], look["chevronOpacity"] = inks(up)
            if symbol(up) != "chevronUp" or symbol(down) != "chevronDown":
                fail(f"stepper {kind}: unexpected chevrons")
            text = child(root, "Text") or find(root, "Text")
            if text is not None and text["type"] == "TEXT":
                look["text"], look["textOpacity"] = inks(text)
            active = WINDOW_STATES[p.get("Active Window", "True")]
            looks[f"{kind}.{STEPPER_STATES[p['State']]}.{active}"] = look
    return dict(sorted(looks.items()))


def segment_looks(kit, inks):
    looks = {}
    for v in kit.variants(SEGMENT):
        p = v["variant"]
        root = v["layers"]
        layers, opacity = bezel(child(root, "BG"))
        look = {"bezel": layers, "bezelOpacity": opacity}
        look["label"], look["labelOpacity"] = inks(child(root, "Label"))
        looks[".".join([SELECTIONS[p["Selection"]], STATES[p["State"]], WINDOW_STATES[p["Active Window"]]])] = look
    return dict(sorted(looks.items()))


def segmented_control(kit, inks):
    """The segmented control's own backing and its separators, from the kit's
    three-segment, nothing-selected variant."""
    for v in kit.variants(SEGMENTED_CONTROL):
        p = v["variant"]
        if p["Buttons"] == "3" and p["Selected"] == "None" and p["Active Window"] == "True":
            root = v["layers"]
            layers, opacity = bezel(child(root, "BG"))
            sep = find(root, "Separator")
            colour, sep_opacity = inks(sep)
            return {"bezel": layers, "bezelOpacity": opacity, "separator": colour,
                    "separatorOpacity": sep_opacity, "separatorWidth": sep["w"],
                    "overlap": -root["layout"]["spacing"]}
    fail("no three-segment segmented control")


def toolbar_segment_looks(kit, inks):
    looks, sizes = {}, {}
    for size, set_id in sorted(TOOLBAR_SEGMENT_BUTTONS.items()):
        for v in kit.variants(set_id):
            root = v["layers"]
            sym = child(root, "Symbol")
            look = {"fill": "", "fillOpacity": 0}
            if root.get("fills"):
                look["fill"], look["fillOpacity"] = inks(root)
            look["label"], look["labelOpacity"] = inks(sym)
            looks[v["variant"]["State"].lower()] = look
            if v["variant"]["State"] == "Idle":
                sizes[size] = {"buttonWidth": root["w"], "buttonHeight": root["h"], "labelSize": sym["text"]["size"],
                               "labelWeight": sym["text"]["weight"]}
    for v in kit.variants(TOOLBAR_SEGMENTED):
        p = v["variant"]
        if p["Buttons"] == "2" and p["Selected"] == "1":
            root = v["layers"]
            spacer = child(root, "Spacer")
            sizes[p["Size"].lower()].update({"height": root["h"], "padding": root["layout"]["padding"][0],
                                             "spacer": spacer["w"]})
    # WAVEOS_ADDITIONS: on the 36-point capsule WaveOS's segments are 32 wide and 36 apart
    # (Files's views, a capsule 148 wide; Font Book's, 112), the kit's 30 and 33.
    sizes["xl"].update({"buttonWidth": 32, "spacer": 4})
    # The chosen segment's fill as plain alpha, as a toolbar group's pill has it: the vibrant
    # grey itself, near black in Dark, is made to be added on.
    looks["selected"]["fill"] = "fillsVibrantSecondaryAlpha"
    return dict(sorted(looks.items())), dict(sorted(sizes.items()))


def knob_look(knob):
    """A slider's knob: its white, folded into one colour (the kit lays white over white,
    plain and lightening, which comes to one white of the combined opacity), its
    shadows, and whether it is the clear glass one (held)."""
    paints = [f for layer in [knob] + knob.get("children", []) for f in layer.get("fills", [])
              if f.get("type") == "SOLID" and f.get("blend") in (None, "LIGHTEN") and f["hex"].startswith("#FFFFFF")]
    clear = 1.0
    for f in paints:
        clear *= 1 - alpha(f["hex"])
    effects = [e for layer in [knob] + knob.get("children", []) for e in layer.get("effects", [])
               if e["type"] == "DROP_SHADOW"]
    white = round((1 - clear) * 255)
    return {"knobFill": f"#FFFFFF{white:02X}", "knobGlass": not paints, "knobOpacity": knob.get("opacity", 1),
            "knobShadow": [shadow(e) for e in effects]}


def slider_looks(kit, inks):
    looks = {}
    for v in kit.variants(TRACK_FILLED):
        p = v["variant"]
        layers, opacity = bezel(find(v["layers"], "Track Filled"))
        looks[f"filled.{STATES[p['State']]}.{WINDOW_STATES[p['Active']]}"] = {"bezel": layers, "bezelOpacity": opacity}
    for v in kit.variants(TRACK_FILLED_CENTRED):
        p = v["variant"]
        layers, opacity = bezel(find(v["layers"], "Track Filled"))
        look = {"bezel": layers, "bezelOpacity": opacity}
        look["midline"], look["midlineOpacity"] = inks(find(v["layers"], "Midline"))
        look["midlineWidth"] = find(v["layers"], "Midline")["w"]
        looks[f"centredFilled.{STATES[p['State']]}.{WINDOW_STATES[p['Active']]}"] = look
    for kind, set_id in (("unfilled", TRACK_UNFILLED), ("centredUnfilled", TRACK_UNFILLED_CENTRED)):
        for v in kit.variants(set_id):
            layers, opacity = bezel(find(v["layers"], "Track Filled"))
            ticks = child(v["layers"], "Ticks")
            tick = ticks["children"][0]
            colour, tick_opacity = inks(tick, ticks.get("opacity", 1))
            looks[f"{kind}.{STATES[v['variant']['State']]}"] = {
                "bezel": layers, "bezelOpacity": opacity, "tick": colour, "tickOpacity": tick_opacity}
    for v in kit.variants(SLIDER_KNOB):
        p = v["variant"]
        looks[f"knob.{p['Style'].lower()}.{STATES[p['State']]}"] = knob_look(child(v["layers"], "Knob"))
    return dict(sorted(looks.items()))


def slider_shapes(kit):
    """Where the kit's slider puts its ticks: their size, how many it draws (one for
    each of its Value steps) and how far below the track's frame."""
    for v in kit.variants(SLIDER):
        p = v["variant"]
        if p["Ticks"] == "True" and p["State"] == "Idle" and p["Value"] == "50%" and p["Active"] == "True":
            track = child(v["layers"], "Track Unfilled")
            ticks = child(track, "Ticks")
            tick = ticks["children"][0]
            # The track's frame reaches past the slider's ends (the knob's centre goes from
            # one end to the other, and the track runs on under it).
            idle = [u for u in kit.variants(TRACK_UNFILLED) if u["variant"]["State"] == "Idle"][0]["layers"]
            return {"sliderTrackFrame": track["h"], "sliderTrackOverhang": -child(idle, "Track")["x"],
                    "sliderTickSize": tick["w"], "sliderTickCount": len(ticks["children"])}
    fail("no ticked slider")


def dial_looks(kit, inks):
    looks = {}
    for v in kit.variants(DIAL):
        root = v["layers"]
        layers, opacity = bezel(child(root, "BG"))
        look = {"bezel": layers, "bezelOpacity": opacity}
        knob = child(root, "Knob")
        look["knob"], look["knobOpacity"] = inks(knob)
        looks[STATES[v["variant"]["State"]]] = look
    knob = child(kit.variants(DIAL)[0]["layers"], "Knob")
    return dict(sorted(looks.items())), {"dialKnobWidth": knob["w"]}


def progress(kit, inks):
    shapes, looks = {}, {}
    for v in kit.variants(PROGRESS_BAR):
        p = v["variant"]
        root = v["layers"]
        shapes[f"progressBarHeight{p['Size']}"] = root["h"]
        if p["Percentage"] == "50%":
            track, track_opacity = bezel(child(root, "Unfilled"))
            fill, fill_opacity = bezel(child(root, "Fill"))
            looks["bar"] = {"track": track, "trackOpacity": track_opacity, "fill": fill, "fillOpacity": fill_opacity}
    for v in kit.variants(PROGRESS_BAR_INDETERMINATE):
        mask = child(v["layers"], "Mask")
        if mask is not None:
            shapes["progressBarSweep"] = mask["w"] / v["layers"]["w"]
    for v in kit.variants(PROGRESS_CIRCLE):
        root = v["layers"]
        ring = child(root, "Ring")
        arc = child(root, "Combined Shape")
        # The ring is the kit's circle less a smaller one: how much smaller is the second
        # subpath's start, which is on the inner circle's left edge.
        inner = float(re.search(r"ZM([0-9.]+) ", ring["fillPath"][0]).group(1))
        shapes[f"progressCircle{v['variant']['Size']}"] = ring["w"]
        shapes[f"progressCircle{v['variant']['Size']}RingWidth"] = inner
        if v["variant"]["Size"] == "Large":
            colour, opacity = inks(ring)
            looks["circle"] = {"track": colour, "trackOpacity": opacity,
                               "arc": "accent", "arcOpacity": 1}
            if arc["fills"][0]["hex"] != "#007AFFFF":
                fail("the progress circle is no longer the kit's old blue: read it as the accent")
    return dict(sorted(shapes.items())), looks


def scroll_bar(kit, inks):
    variants = kit.variants(SCROLLBAR)
    thumbs = []
    for v in variants:
        frame = v["layers"]["children"][0]
        thumbs.append(frame["children"][0])
    root = variants[0]["layers"]
    frame = root["children"][0]
    colour, opacity = inks(thumbs[0])
    return ({"scrollBarWidth": root["w"], "scrollBarThumbWidth": thumbs[0]["w"], "scrollBarInset": frame["x"],
             "scrollBarThumbMinimum": min(t["h"] for t in thumbs)},
            {"thumb": colour, "thumbOpacity": opacity})


def disclosure_looks(kit, inks):
    looks = {}
    for v in kit.variants(DISCLOSURE_BUTTON):
        p = v["variant"]
        root = v["layers"]
        layers, opacity = bezel(child(root, "BG"))
        look = {"bezel": layers, "bezelOpacity": opacity}
        look.update(glyph_look(texts(root)[0], inks))
        looks[f"button.{'open' if p['Disclosed'] == 'True' else 'closed'}.{STATES[p['State']]}"] = look
    shapes = {}
    for kind, set_id, prop in (("folder", DISCLOSURE_FOLDER, "Expanded"), ("header", DISCLOSURE_HEADER, "Expanded"),
                               ("chevron", FORM_CHEVRON, "Disclosed")):
        for v in kit.variants(set_id):
            root = v["layers"]
            t = texts(root)[0]
            look = glyph_look(t, inks)
            look["glyphSize"] = t["text"]["size"]
            look["glyphWeight"] = t["text"]["weight"]
            looks[f"{kind}.{'open' if v['variant'][prop] == 'True' else 'closed'}"] = look
            shapes[f"disclosure{kind[0].upper()}{kind[1:]}Width"] = root["w"]
            shapes[f"disclosure{kind[0].upper()}{kind[1:]}Height"] = root["h"]
    return dict(sorted(looks.items())), shapes


def help_button(kit, inks):
    looks = {}
    for v in kit.variants(HELP_BUTTON):
        root = v["layers"]
        look = {"fill": "helpButtonFill", "fillOpacity": root.get("opacity", 1),
                "shadow": []}
        glyph, glyph_opacity = inks(texts(root)[0])
        look.update({"glyph": symbol(texts(root)[0]), "glyphColor": glyph, "glyphOpacity": glyph_opacity})
        looks["idle" if v["variant"]["Enabled"] == "True" else "disabled"] = look
    root = kit.variants(HELP_BUTTON)[0]["layers"]
    t = texts(root)[0]
    return dict(sorted(looks.items())), {"helpButtonSize": 24, "helpButtonGlyphSize": t["text"]["size"]}


def colour_well(kit):
    shapes, groups = {}, {}
    for v in kit.variants(COLOR_WELL):
        root = v["layers"]
        if v["variant"]["Color Selected"] == "False":
            button = child(root, "Button")
            swatch = child(root, "Color")
            shapes.update({"colorWellSize": root["w"], "colorWellRing": button["strokeWeight"],
                           "colorWellSwatch": swatch["w"], "colorWellSwatchInset": swatch["x"]})
            groups["spectrum"] = [[s["pos"], s["hex"]] for s in button["strokes"][0]["stops"]]
        else:
            radial = [f for f in root["fills"] if f["type"] == "GRADIENT_RADIAL"][0]
            groups["highlight"] = [[s["pos"], s["hex"]] for s in radial["stops"]]
    return shapes, groups


def second_set_controls(kit, tokens, variables, colours):
    """Everything the second set of controls reads from the kit: looks tables (for
    Tokens.qml only), measurements that do not change with size (into the shapes), and
    the colours it adds to the palette."""
    for key in ("fieldFill", "glyphBlack", "helpButtonFill", "edge"):
        colours[key] = [SECOND_SET_ADDITIONS[f"{key}.light"], SECOND_SET_ADDITIONS[f"{key}.dark"]]
        ADDITION_NOTES[key] = "  // WAVEOS_ADDITIONS (second set)"
    inks = Inks(tokens, variables)
    looks, shapes, data = {}, {}, {}

    looks["popUpButtonLooks"] = pop_up_looks(kit, inks)
    # WAVEOS_ADDITIONS: the pop-up inside a form's row, borderless (see POP_UP_FORM).
    looks["popUpFormLooks"] = POP_UP_FORM
    menu = kit.component(POP_UP_WITH_MENU)["layers"]
    shapes["popUpLabelSpacing"] = kit.variants(POP_UP_BUTTON)[0]["layers"]["layout"]["spacing"]
    shapes["popUpMenuSpacing"] = menu["layout"]["spacing"]
    looks["toolbarButtonLooks"], data["toolbarButtonSizes"] = toolbar_looks(kit, inks)
    looks["fieldLooks"] = field_looks(kit, INPUT_FIELDS)
    looks["searchFieldBezelLooks"] = field_looks(kit, SEARCH_FIELDS)
    looks["textFieldLooks"] = text_field_looks(kit, inks)
    looks["searchFieldLooks"] = search_field_looks(kit, inks)
    looks["toolbarSearchLooks"], data["toolbarSearchSizes"] = toolbar_search(kit, inks)
    search_bg = kit.variants(SEARCH_FIELDS)[0]["layers"]
    # The search field is round-ended: its backing's layers have the kit's 1000.
    shapes["searchFieldRadius"] = max(c.get("radius", 0) for c in search_bg["children"])
    # The room the search field's glyphs (magnifying glass, clear button) each take.
    shapes["searchGlyphWidth"] = kit.component(SEARCH_GLASS)["layers"]["w"]
    looks["comboBoxLooks"] = combo_box_looks(kit, inks)
    looks["stepperLooks"] = stepper_looks(kit, inks)
    outside = kit.variants(STEPPERS["outsideField"])[0]["layers"]
    shapes["stepperFieldSpacing"] = outside["layout"]["spacing"]
    looks["segmentLooks"] = segment_looks(kit, inks)
    data["segmentedControl"] = segmented_control(kit, inks)
    looks["toolbarSegmentLooks"], data["toolbarSegmentSizes"] = toolbar_segment_looks(kit, inks)
    looks["sliderLooks"] = slider_looks(kit, inks)
    shapes.update(slider_shapes(kit))
    looks["dialLooks"], dial = dial_looks(kit, inks)
    shapes.update(dial)
    bars, looks_progress = progress(kit, inks)
    shapes.update(bars)
    data["progressLooks"] = looks_progress
    bar, data["scrollBarLook"] = scroll_bar(kit, inks)
    shapes.update(bar)
    looks["disclosureLooks"], disclosure = disclosure_looks(kit, inks)
    shapes.update(disclosure)
    looks["helpButtonLooks"], helps = help_button(kit, inks)
    shapes.update(helps)
    wells, data["colorWellGradients"] = colour_well(kit)
    shapes.update(wells)

    # Every colour named has to be in the palette.
    def check(value, where):
        if isinstance(value, dict):
            for k, v in value.items():
                if isinstance(v, str) and (k in ("label", "indicatorColor", "glyphColor", "text", "cursor", "fill",
                                                 "ring", "separator", "chevronColor", "magnifierColor", "clearColor", "midline", "tick", "knob", "thumb",
                                                 "track", "arc", "pressed")) and v:
                    if v not in colours and v not in ("accent", "accentLabel"):
                        fail(f"{where} uses {v}, which is not a colour of the palette")
                check(v, where)
        elif isinstance(value, list):
            for item in value:
                if isinstance(item, list) and len(item) == 2 and isinstance(item[0], str):
                    if item[0] not in colours and item[0] not in ("accent", "accentLabel"):
                        fail(f"{where} uses {item[0]}, which is not a colour of the palette")
                else:
                    check(item, where)
    for name, table in {**looks, **data}.items():
        check(table, name)
    return looks, dict(sorted(shapes.items())), dict(sorted(data.items()))


def with_second_set(tokens_text, second):
    """Tokens.qml with the second set's measurements and tables added at its end."""
    looks, shapes, data = second
    end = tokens_text.rstrip().rfind("}")
    lines = ["",
             "    // The second set of controls (pop-up and pull-down buttons, combo box, fields,",
             "    // steppers, segmented controls, sliders, progress, scroll bars, disclosure, help,",
             "    // colour well): measurements that do not change with size.",
             ]
    lines += [f"    readonly property real {k}: {num(v)}" for k, v in shapes.items()]
    lines += ["    // Motion (not in the kit: SECOND_SET_ADDITIONS in build.py).",
              f"    readonly property int progressSweepDuration: {SECOND_SET_ADDITIONS['progressSweepDuration']}",
              f"    readonly property int progressSpinDuration: {SECOND_SET_ADDITIONS['progressSpinDuration']}",
              "    // How Glyph.qml draws the kit's symbols (GLYPH_GEOMETRY in build.py: not in the",
              "    // kit), as fractions of the symbol's point size.",
              f"    readonly property var glyphGeometry: {container_value(GLYPH_GEOMETRY)}",
              "",
              "    // How each of them looks in each state, read from the kit's variants, keyed by the",
              "    // variant. A backing is layers [colour, opacity] as for the first set; a colour is",
              "    // a name in Palette; a glyph is the name Glyph.qml draws it by.",
              ]
    for name, table in {**looks, **data}.items():
        lines.append(f"    readonly property var {name}: ({{")
        items = list(table.items())
        for i, (key, value) in enumerate(items):
            lines.append(f"        {json.dumps(key)}: {qml_value(value)}{',' if i < len(items) - 1 else ''}")
        lines.append("    })")
    return tokens_text[:end].rstrip("\n") + "\n" + "\n".join(lines) + "\n}\n"


# ---------------------------------------------------------------------------- writing

HEADER = """\
GENERATED FILE: do not edit. Written by shared/design/tokens/build.py from the WaveOS
design kit in Figma, decoded into {tokens_file} and {components_file}
(source: {source}).
Change build.py, or the kit, and run it again.\
"""


def comment(text, prefix):
    return "\n".join(prefix + line if line else prefix.rstrip() for line in text.splitlines())


def qml_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return num(value)
    if isinstance(value, str):
        if re.fullmatch(r"#[0-9A-Fa-f]{8}", value):
            return f'"{argb(value)}"'
        return json.dumps(value)
    if isinstance(value, list):
        return "[" + ", ".join(qml_value(v) for v in value) + "]"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"{json.dumps(k)}: {qml_value(v)}" for k, v in value.items()) + " }"
    fail(f"cannot write {value!r}")


def write(path, text):
    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {path.relative_to(OUT.parent.parent).as_posix()}")


# Colours that are not, or not wholly, the kit's.
ADDITION_NOTES = {
    "controlsTint": "  // the accent colour",
    "controlsDestructiveRed": "  // dark: WAVEOS_ADDITIONS, the destructive red",
    "fillsOpaqueQuinary": "  // the quinary fill",
    "graysGray": "  // dark: the gray",
    "windowBackground": "  // dark: WAVEOS_ADDITIONS, a dark window",
    "textBackground": "  // WAVEOS_ADDITIONS: a document's page",
    "windowRim": "  // WAVEOS_ADDITIONS: the line inside a window's edge; dark",
    "sidebarGlass": "  // WAVEOS_ADDITIONS: a window's sidebar glass, fitted to Settings",
    "sidebarGlassInactive": "  // WAVEOS_ADDITIONS: the sidebar in a window not in use",
    "controlFill": "  // WAVEOS_ADDITIONS",
    "controlShade": "  // WAVEOS_ADDITIONS",
    "switchMark": "  // WAVEOS_ADDITIONS",
}


def palette_qml(header, colours):
    lines = [comment(header, "// "), "import QtQuick", "",
             "// Every colour of the kit, for one appearance. Tokens has one of these for Light and",
             "// one for Dark; a control takes the one its `dark` says.",
             "QtObject {",
             "    // Which appearance this is.",
             "    property bool dark: false",
             "    // The accent the user chose, or transparent for the kit's own.",
             '    property color chosenAccent: "transparent"',
             ""]
    for key, (light, dark) in colours.items():
        note = ADDITION_NOTES.get(key, "")
        lines.append(f"    readonly property color {key}: dark ? {qml_value(dark)} : {qml_value(light)}{note}")
    lines += ["",
              "    // The accent: what the user chose, or the kit's tint. Fills (a coloured button, a",
              "    // switch that is on) take `accent`; text and glyphs drawn in it take `accentLabel`,",
              "    // which is the kit's blue until a colour is chosen.",
              "    readonly property color accent: chosenAccent.a > 0 ? chosenAccent : controlsTint",
              "    readonly property color accentLabel: chosenAccent.a > 0 ? chosenAccent : accentsBlue",
              "}", ""]
    return "\n".join(lines)


def metrics_qml(header, metrics):
    lines = [comment(header, "// "), "import QtQuick", "import WaveOS.Design", "",
             "// The kit's Sizes collection: every measurement that changes with a control's size,",
             "// for one size. Tokens has one of these for each Design.ControlSize.",
             "QtObject {",
             "    property int controlSize: Design.Medium",
             ""]
    for key, values in metrics.items():
        lines.append(f"    readonly property real {key}: [{', '.join(num(v) for v in values)}][controlSize]")
    lines += ["}", ""]
    return "\n".join(lines)


def tokens_qml(header, styles, shadows, blurs, kitvars, shapes, groups, glass, recurring, looks, canvas):
    L = [comment(header, "// "), "pragma Singleton", "import QtQuick", "import WaveOS.Design", "",
         "// The design system's values, all from the kit. How to use them is in README.md.",
         "QtObject {",
         "    id: tokens",
         "",
         "    // The system's appearance and accent (Settings → Appearance). Set either to",
         "    // override it for the whole app.",
         "    property bool dark: Design.dark",
         "    property color chosenAccent: Design.accent",
         "    // Set by a program whose windows are always the one in use (a full-screen",
         "    // surface: the setup assistant, the lock screen): every control's",
         "    // windowActive is then true, as if each had windowActive: true.",
         "    property bool alwaysActive: false",
         "",
         "    // Colours: one palette for each appearance, and the one in use.",
         "    readonly property Palette lightColors: Palette { dark: false; chosenAccent: tokens.chosenAccent }",
         "    readonly property Palette darkColors: Palette { dark: true; chosenAccent: tokens.chosenAccent }",
         "    readonly property Palette colors: dark ? darkColors : lightColors",
         "    // What the kit's components sit on in its file: for comparing with it, not for use.",
         ] + [f"    readonly property color {k}: {qml_value(v)}" for k, v in canvas.items()] + [
         "",
         "    // Measurements: one set for each control size.",
         ]
    for i, mode in enumerate(SIZE_MODES):
        L.append(f"    readonly property Metrics {mode.lower()}Metrics: Metrics {{ controlSize: Design.{mode} }}")
    L += ["    function metrics(size) {",
          "        switch (size) {"]
    for mode in SIZE_MODES:
        L.append(f"        case Design.{mode}: return {mode.lower()}Metrics")
    L += ["        }",
          "        return mediumMetrics",
          "    }",
          "",
          "    // Type. The kit's sizes and line heights, in the system's own font, Inter, at the",
          "    // weight and spacing, and from 20 px in the display cut, that give the kit's type",
          "    // its widths, heights and ink: measured on menus, Control Center, Settings and",
          "    // the Store at 2x (see INTERFACE_TRACKING and INTERFACE_WEIGHT in tokens/build.py).",
          "    // The display cut of the system's font, which the kit's sizes from 20 up are matched in:",
          "    // Inter Display while the font is Inter, the font itself otherwise.",
          "    readonly property string displayFamily: Qt.application.font.family === \"Inter\"",
          "                                            ? \"Inter Display\" : Qt.application.font.family",
          ]
    for key, s in styles.items():
        family = "family: tokens.displayFamily, " if s["size"] >= DISPLAY_FROM else ""
        L.append(f"    readonly property font {key}: Qt.font({{ {family}"
                 f"pixelSize: {num(s['size'])}, weight: {s['weight']}, letterSpacing: {num(s['tracking'])} }})")
        L.append(f"    readonly property real {key}LineHeight: {num(s['lineHeight'])}")
    L += ["    // What a component draws the kit's type of a size and weight in, as the text styles",
          "    // above are: the weight (the kit's medium at 13 px is drawn regular), and how close.",
          "    // See INTERFACE_WEIGHT and INTERFACE_TRACKING in tokens/build.py.",
          "    function textWeight(pixelSize, weight) {"]
    for (size, weight), drawn in INTERFACE_WEIGHT.items():
        L.append(f"        if (pixelSize === {size} && weight === {weight}) return {drawn}")
    L += ["        return weight",
          "    }",
          "    function textSpacing(pixelSize) {",
          "        switch (pixelSize) {"]
    for size, tracking in INTERFACE_TRACKING.items():
        L.append(f"        case {size}: return {num(tracking)}")
    L += ["        }",
          "        return 0",
          "    }"]
    heights = sorted({(s["size"], s["lineHeight"]) for s in styles.values()})
    L += ["    // The line height the kit gives type of a size: what a control's label of a",
          "    // smaller or larger size takes.",
          "    function lineHeight(pixelSize) {",
          "        switch (pixelSize) {"]
    for size, height in heights:
        L.append(f"        case {num(size)}: return {num(height)}")
    L += ["        }",
          "        return Math.ceil(pixelSize * 1.25)",
          "    }"]
    L += ["",
          "    // Shapes: corners, and the focus ring drawn around a control that has the keyboard.",
          ]
    for key, value in shapes.items():
        L.append(f"    readonly property real {key}: {num(value)}")
    L += ["    // Corner radii and gaps between things that the kit uses most, most used first.",
          f"    readonly property var recurringRadii: {qml_value([r['radius'] for r in recurring['cornerRadii']])}",
          f"    readonly property var recurringSpacing: {qml_value([s['spacing'] for s in recurring['stackSpacing']])}",
          "",
          "    // Effects. A shadow is a list of {x, y, blur, spread, color, inner}, bottom first;",
          "    // colours are #AARRGGBB.",
          ]
    for key, value in {**shadows, **groups}.items():
        L.append(f"    readonly property var {key}: {qml_value(value)}")
    for key, value in blurs.items():
        L.append(f"    readonly property real {key}: {num(value)}")
    L += ["",
          "    // Liquid Wave: the kit's glass parameters, and its three glass materials (fills with",
          "    // their blend modes, shadows and the glass effect) for each mode.",
          ]
    for key, value in kitvars.items():
        L.append(f"    readonly property real {key}: {num(value)}")
    L.append(f"    readonly property var liquidGlassEffects: {qml_value([glass_effect(g) for g in recurring['glass']])}")
    L.append("    readonly property var liquidGlassMaterials: ({")
    items = list(glass.items())
    for i, (key, value) in enumerate(items):
        L.append(f"        {json.dumps(key)}: {qml_value(value)}{',' if i < len(items) - 1 else ''}")
    L.append("    })")
    L += ["",
          "    // Motion (not in the kit: WAVEOS_ADDITIONS).",
          f"    readonly property int switchKnobDuration: {WAVEOS_ADDITIONS['switchKnobDuration']}",
          f"    readonly property var switchKnobCurve: {qml_value(WAVEOS_ADDITIONS['switchKnobCurve'])}",
          "",
          "    // How each control looks in each state, read from the kit's variants. The key is",
          "    // the variant: for a push button style.on|off.state.active|inactive, for the",
          "    // others selection.state.active|inactive, with state idle, clicked or disabled.",
          "    // `bezel` is the backing's layers, bottom first, as [colour, opacity]; colours are",
          "    // names in Palette.",
          ]
    for name, table in looks.items():
        L.append(f"    readonly property var {name}: ({{")
        items = list(table.items())
        for i, (key, value) in enumerate(items):
            L.append(f"        {json.dumps(key)}: {qml_value(value)}{',' if i < len(items) - 1 else ''}")
        L.append("    })")
    L += ["}", ""]
    return "\n".join(L)


def cpp_shadows(values):
    return "{{" + ", ".join(
        f"{{{num(s['x'])}, {num(s['y'])}, {num(s['blur'])}, {num(s['spread'])}, {qrgb(s['color'])}, "
        f"{'true' if s['inner'] else 'false'}}}" for s in values) + "}}"


CPP_LAYERS = {"controlFill": "Layer::Fill", "controlShade": "Layer::Shade", "accent": "Layer::Accent",
              "controlsDestructiveRed": "Layer::Destructive"}


def tokens_h(header, colours, metrics, styles, shadows, blurs, kitvars, shapes, groups, looks, second, containers):
    L = [comment(header, "// "), "#pragma once", "",
         "#include <array>", "#include <cstdint>", "#include <string_view>", "",
         "// The design system's values for C++: the same as Tokens.qml. Colours are 0xAARRGGBB,",
         "// which is a QRgb: QColor::fromRgba(colour.light).",
         "namespace WaveOS::Design", "{", "",
         "struct ColorPair {", "    std::uint32_t light;", "    std::uint32_t dark;",
         "    constexpr std::uint32_t operator()(bool dark) const { return dark ? this->dark : light; }", "};",
         "",
         "// The order of Design.ControlSize in QML; index the per-size arrays with it.",
         "enum class ControlSize : int { " + ", ".join(SIZE_MODES) + " };",
         "constexpr int sizeIndex(ControlSize size) { return static_cast<int>(size); }", "",
         "struct TextStyle {", "    double size;", "    int weight;", "    double lineHeight;", "    double tracking;", "};",
         "",
         "struct Shadow {", "    double x;", "    double y;", "    double blur;", "    double spread;",
         "    std::uint32_t color;", "    bool inner;", "};", "",
         "// A layer of a control's backing: what colour it is (Fill is black in Light and white",
         "// in Dark, Shade is black in both) and how opaque.",
         "enum class Layer : int { Fill, Shade, Accent, Destructive };",
         "struct BezelLayer {", "    Layer layer;", "    double opacity;", "};", "",
         "// A palette colour at an opacity of its own: how the second set's and the",
         "// containers' tables give a colour (Tokens.qml's [name, opacity]).",
         "struct Tint {", "    const ColorPair *color;", "    double opacity;",
         "    constexpr std::uint32_t operator()(bool dark) const",
         "    {",
         "        const std::uint32_t c = (*color)(dark);",
         "        const auto a = static_cast<std::uint32_t>(((c >> 24) & 0xFF) * opacity + 0.5);",
         "        return (a << 24) | (c & 0xFFFFFF);",
         "    }",
         "};", "",
         "struct GradientStop {", "    double position;", "    std::uint32_t color;", "};", "",
         "// How a control looks in one state; see Tokens.qml for the keys. Unused fields are",
         "// empty: a push button has no glyph, a checkbox no knob.",
         "struct ControlLook {", "    std::string_view key;", "    std::array<BezelLayer, 2> bezel;",
         "    int bezelLayers;", "    double bezelOpacity;", "    const ColorPair *label;", "    double labelOpacity;",
         "    std::string_view glyph;", "    const ColorPair *glyphColor;", "    double glyphOpacity;",
         "    std::uint32_t knobFill;", "    bool knobGlass;", "    double knobOpacity;", "    bool trailing;",
         "    std::string_view mark;", "    const ColorPair *markColor;", "    double markOpacity;", "};", "",
         "// Colours. Where the kit gives none (accent and destructive red in Dark, the control",
         "// fills, the switch's marks, the dark window), WAVEOS_ADDITIONS in build.py does; where",
         "// WaveOS draws a kit colour otherwise (the accent, the quinary fill, Dark's gray),",
         "// MEASURED does. The accent the user chose goes where controlsTint (fills,",
         "// Layer::Accent) and accentsBlue (text and glyphs) are: a look that names either means",
         "// the accent.",
         ]
    for key, (light, dark) in colours.items():
        L.append(f"inline constexpr ColorPair {key}{{{qrgb(light)}, {qrgb(dark)}}};")
    L += ["", "// Measurements, one per ControlSize."]
    for key, values in metrics.items():
        L.append(f"inline constexpr std::array<double, 5> {key}{{{', '.join(num(v) for v in values)}}};")
    L += ["", f"// Type, in the system's font (Inter), at the weight and spacing that give the kit's",
          f"// type its widths and ink; from {DISPLAY_FROM} px in its display cut (Inter Display), as Tokens.qml has it."]
    for key, s in styles.items():
        L.append(f"inline constexpr TextStyle {key}{{{num(s['size'])}, {s['weight']}, {num(s['lineHeight'])}, {num(s['tracking'])}}};")
    L += ["", "// Shapes and the focus ring."]
    for key, value in shapes.items():
        L.append(f"inline constexpr double {key} = {num(value)};")
    L += ["", "// Effects."]
    for key, value in {**shadows, **groups}.items():
        L.append(f"inline constexpr std::array<Shadow, {len(value)}> {key}{cpp_shadows(value)};")
    for key, value in {**blurs, **kitvars}.items():
        L.append(f"inline constexpr double {key} = {num(value)};")
    L += ["", "// Motion (WAVEOS_ADDITIONS).",
          f"inline constexpr int switchKnobDuration = {WAVEOS_ADDITIONS['switchKnobDuration']};", "",
          "// Control looks, by state."]
    for name, table in looks.items():
        L.append(f"inline constexpr std::array<ControlLook, {len(table)}> {name}{{{{")
        for key, look in table.items():
            layers = look["bezel"]
            if len(layers) > 2:
                fail(f"{name} {key} has more than two backing layers")
            padded = ", ".join([f"{{{CPP_LAYERS[n]}, {num(o)}}}" for n, o in layers]
                               + ["{Layer::Fill, 0}"] * (2 - len(layers)))
            ref = lambda n: "nullptr" if not n else ("&" + {"accent": "controlsTint", "accentLabel": "accentsBlue"}.get(n, n))
            fields = [
                f'"{key}"', f"{{{{{padded}}}}}", str(len(layers)), num(look["bezelOpacity"]),
                ref(look.get("label")), num(look.get("labelOpacity", 0)),
                f'"{look.get("glyph", "")}"', ref(look.get("glyphColor")), num(look.get("glyphOpacity", 0)),
                qrgb(look.get("knobFill", "#00000000")), "true" if look.get("knobGlass") else "false",
                num(look.get("knobOpacity", 0)), "true" if look.get("trailing") else "false",
                f'"{look.get("mark", "")}"', ref(look.get("markColor")), num(look.get("markOpacity", 0)),
            ]
            L.append("    ControlLook{" + ", ".join(fields) + "},")
        L.append("}};")
    second_looks, second_shapes, second_data = second
    tables = CppTables(colours)
    L += ["", "// The second set of controls (pop-up and pull-down buttons, combo box, fields,",
          "// steppers, segmented controls, sliders, progress, scroll bars, disclosure, help,",
          "// colour well): measurements that do not change with size, then each one's table",
          "// as Tokens.qml has it (see CppTables in build.py for how a value is written)."]
    L += [f"inline constexpr double {k} = {num(v)};" for k, v in second_shapes.items()]
    L += [f"inline constexpr int progressSweepDuration = {SECOND_SET_ADDITIONS['progressSweepDuration']};",
          f"inline constexpr int progressSpinDuration = {SECOND_SET_ADDITIONS['progressSpinDuration']};"]
    for name, table in {**second_looks, **second_data}.items():
        L += tables.table(name, table)
    L += ["", "// How the kit's symbols are drawn without their font (Glyph.qml draws the same)."]
    L += tables.table("glyphGeometry", GLYPH_GEOMETRY)
    L += ["", "// The containers: menus, popovers, tool tips, alerts, sheets, notifications, window",
          "// chrome and toolbars, sidebars, lists, forms and the Liquid Wave they are made of."]
    for name, table in containers.items():
        L += tables.table(name, table)
    L += ["", "} // namespace WaveOS::Design", ""]
    return "\n".join(L)


CPP_KEYWORDS = {"default", "delete", "new", "short", "long", "int", "float", "double", "char", "bool",
                "auto", "case", "class", "const", "do", "else", "enum", "for", "if", "inline", "namespace",
                "operator", "private", "public", "register", "return", "signed", "static", "struct", "switch",
                "template", "this", "true", "false", "try", "union", "unsigned", "using", "virtual", "void",
                "volatile", "while", "and", "or", "not", "xor"}


def cpp_name(key):
    """A table's key as a C++ name: "neutral.on.idle" is neutral_on_idle."""
    name = re.sub(r"[^A-Za-z0-9_]", "_", str(key))
    if name[0].isdigit():
        name = "_" + name
    return name + "_" if name in CPP_KEYWORDS else name


class CppTables:
    """Writes the second set's and the containers' tables (Tokens.qml's popUpButtonLooks,
    menuLooks, ...) into tokens.h, so that C++ has every value QML has. Each table is a
    namespace, each key a constant or a namespace of its own, by what its value is:

      a number                     double          a flag            bool
      a palette colour's name      const ColorPair *   (accent: controlsTint; accentLabel: accentsBlue)
      [colour, opacity]            Tint            [[colour, opacity], ...]   std::array<Tint, N>
      a font {size, weight, ...}   TextStyle       a list of shadows          std::array<Shadow, N>
      a list of numbers            std::array<double, N>  (padding is [top, right, bottom, left])
      [[position, #colour], ...]   std::array<GradientStop, N>
      other text                   std::string_view
      {...}                        namespace       null (the look has none)   left out
    """

    def __init__(self, colours):
        self.colours = colours

    def colour(self, name):
        if name in ("accent", "accentLabel"):
            return "&" + {"accent": "controlsTint", "accentLabel": "accentsBlue"}[name]
        return "&" + name if name in self.colours else None

    def is_tint(self, v):
        return (isinstance(v, list) and len(v) == 2 and isinstance(v[0], str) and self.colour(v[0])
                and isinstance(v[1], (int, float)) and not isinstance(v[1], bool))

    def value(self, v):
        """(type, initialiser) for a leaf, or None for a namespace / nothing."""
        if isinstance(v, bool):
            return "bool", "true" if v else "false"
        if isinstance(v, (int, float)):
            return "double", num(v)
        if isinstance(v, str):
            if self.colour(v):
                return "const ColorPair *", self.colour(v)
            if re.fullmatch(r"#[0-9A-Fa-f]{8}", v):
                return "std::uint32_t", qrgb(v)
            return "std::string_view", json.dumps(v, ensure_ascii=False)
        if self.is_tint(v):
            return "Tint", f"{{{self.colour(v[0])}, {num(v[1])}}}"
        if isinstance(v, list):
            if not v:
                return None
            if all(self.is_tint(x) for x in v):
                return f"std::array<Tint, {len(v)}>", "{{" + ", ".join(f"{{{self.colour(x[0])}, {num(x[1])}}}" for x in v) + "}}"
            if all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in v):
                return f"std::array<double, {len(v)}>", "{" + ", ".join(num(x) for x in v) + "}"
            if all(isinstance(x, dict) and {"x", "y", "blur", "color"} <= set(x) for x in v):
                return f"std::array<Shadow, {len(v)}>", cpp_shadows(v)
            if all(isinstance(x, list) and len(x) == 2 and isinstance(x[1], str) and x[1].startswith("#") for x in v):
                return (f"std::array<GradientStop, {len(v)}>",
                        "{{" + ", ".join(f"{{{num(x[0])}, {qrgb(x[1])}}}" for x in v) + "}}")
            shape = self.shape(v)
            if shape:
                return self.nested(v, shape)
            if all(isinstance(x, str) for x in v):
                return f"std::array<std::string_view, {len(v)}>", "{" + ", ".join(json.dumps(x) for x in v) + "}"
            fail(f"no C++ type for {v!r}")
        if isinstance(v, dict) and {"size", "weight", "lineHeight"} <= set(v) and len(v) <= 4:
            return "TextStyle", f"{{{num(v['size'])}, {v['weight']}, {num(v['lineHeight'])}, {num(v.get('tracking', 0))}}}"
        return None

    def shape(self, v):
        """The dimensions of a list of lists of numbers that are all the same shape, or
        None."""
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            return ()
        if not isinstance(v, list) or not v:
            return None
        inner = [self.shape(x) for x in v]
        if any(i is None for i in inner) or len(set(inner)) != 1:
            return None
        return (len(v),) + inner[0]

    def nested(self, v, shape):
        """std::array<std::array<double, ...>> for a list of lists of numbers."""
        kind = "double"
        for n in reversed(shape):
            kind = f"std::array<{kind}, {n}>"

        def init(x):
            if not isinstance(x, list):
                return num(x)
            return "{{" + ", ".join(init(i) for i in x) + "}}" if isinstance(x[0], list) else                    "{" + ", ".join(num(i) for i in x) + "}"
        return kind, init(v) if len(shape) > 1 else "{" + ", ".join(num(i) for i in v) + "}"

    def table(self, name, table, depth=0):
        pad = "    " * depth
        out = [f"{pad}namespace {cpp_name(name)} {{"]
        for key, v in table.items():
            leaf = self.value(v)
            if leaf is not None:
                kind, init = leaf
                out.append(f"{pad}    inline constexpr {kind} {cpp_name(key)}{init if init.startswith('{') else ' = ' + init};")
            elif isinstance(v, dict):
                out += self.table(key, v, depth + 1)
        out.append(f"{pad}}} // namespace {cpp_name(name)}")
        return out


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    tokens_path, components_path = Path(sys.argv[1]), Path(sys.argv[2])
    if not tokens_path.is_file() or not components_path.is_file():
        sys.exit(__doc__)
    tokens = json.loads(tokens_path.read_text(encoding="utf-8"))
    kit = Kit(json.loads(components_path.read_text(encoding="utf-8")))
    variables = collection(tokens, APPEARANCE)["variables"]

    colours = read_colours(tokens)
    metrics = read_metrics(tokens)
    shapes, groups, glass, label = read_components(kit, colours)
    # Containers (menus, popovers, alerts, windows, sidebars, lists, forms, glass): their
    # looks, and the colours they add to the palette. Written at the end of Tokens.qml.
    containers = container_looks(kit, tokens, colours)
    # Controls (second set): their looks, measurements, and the colours they add to the
    # palette. Written at the end of Tokens.qml.
    second = second_set_controls(kit, tokens, variables, colours)
    colours = dict(sorted(colours.items()))
    styles = read_text_styles(tokens, label)
    shadows, blurs, kitvars = read_effects(tokens)
    canvas = read_canvas(tokens)
    looks = {
        "pushButtonLooks": push_button_looks(kit),
        "switchLooks": switch_looks(kit),
        "checkBoxLooks": toggle_looks(kit, CHECKBOX, "Checkbox"),
        "radioButtonLooks": toggle_looks(kit, RADIO_BUTTON, "Radio Button"),
    }
    # Every colour a look names has to be in the palette.
    for table in looks.values():
        for key, look in table.items():
            names = [n for n, _ in look["bezel"]] + [look.get(k) for k in ("label", "glyphColor", "markColor")]
            for n in names:
                if n and n not in colours and n not in ("accent", "accentLabel"):
                    fail(f"{key} uses {n}, which is not a colour of the palette")

    header = HEADER.format(source="WaveOS design kit (canvas.fig, fig-kiwi)", tokens_file=tokens_path.name,
                           components_file=components_path.name)
    write(OUT / "Palette.qml", palette_qml(header, colours))
    write(OUT / "Metrics.qml", metrics_qml(header, metrics))
    write(OUT / "Tokens.qml", with_second_set(with_containers(tokens_qml(header, styles, shadows, blurs, kitvars,
                                                                         shapes, groups, glass,
                                                                         tokens["recurring"], looks, canvas),
                                                              containers), second))
    write(OUT / "tokens.h", tokens_h(header, colours, metrics, styles, shadows, blurs, kitvars,
                                     shapes, groups, looks, second, containers))


if __name__ == "__main__":
    main()

import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A sign of Control Center's own: the symbol WaveOS's icon set draws for it, in one colour
// (shared/symbols).
D.SymbolIcon {
    id: glyph

    // Which sign: wifi, wifi-off, network, appearance, lock, sleep, power, restart,
    // logout, screenshot, volume-low, volume-high, volume-muted, battery, play, pause,
    // forward or backward. (screenshot is WaveOS's own drawing, not one of those symbols.)
    property string kind: ""
    property color ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
    // How full the battery is drawn, 0 to 1: the battery symbol nearest it.
    property real level: 1

    readonly property string file: {
        if (["play", "pause", "forward", "backward", "focus"].includes(kind))
            return "control-" + kind;
        if (kind !== "battery") {
            return kind;
        }
        return level > 0.875 ? "battery" : level > 0.625 ? "battery-75" : level > 0.375 ? "battery-50"
            : level > 0.125 ? "battery-25" : "battery-0";
    }

    size: ControlMetrics.controlDiscSign
    color: glyph.ink
    source: glyph.kind === "" ? "" : "qrc:/symbols/" + glyph.file + ".svg"
}

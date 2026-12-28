pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A window's close, minimise and zoom buttons, the traffic lights: the kit's Window
// Controls, Standard (a document or app window) or Utility (a panel's smaller ones), in
// their colours in the window in use and grey in another, each ringed by a deeper shade
// of its own colour as WaveOS draws them (the kit's pale colours and light grey ring
// are not; Tokens.windowLooks has the colours measured). While the pointer is
// over them each shows its mark (a cross, a bar, two arrowheads), as WaveOS does; the kit
// draws none, so the marks are WaveOS's (Tokens.windowLooks.mark).
//
// Unless told otherwise they act on their own window: close it, minimise it, and zoom it
// (maximise it, or bring it back). Turn `acts` off to only have the signals.
Row {
    id: controls

    enum Style {
        Standard,
        Utility
    }

    property int style: WindowControls.Standard
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // Whether the buttons do what they show to their window themselves.
    property bool acts: true
    // Whether minimise and zoom can be used; a panel that cannot be minimised has them grey.
    property bool minimizable: true
    property bool zoomable: true
    // Shows the marks as if the pointer were over the buttons (for the gallery).
    property bool showsMarks: hover.hovered

    signal closeClicked()
    signal minimizeClicked()
    signal zoomClicked()

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.windowLooks[style === WindowControls.Utility ? "utility" : "standard"]
    readonly property var mark: Tokens.windowLooks.mark

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    padding: look.padding
    spacing: look.spacing

    HoverHandler {
        id: hover
    }

    Repeater {
        model: [
            { role: "close", mark: "close", usable: true },
            { role: "minimize", mark: "minimize", usable: controls.minimizable },
            { role: "zoom", mark: "zoom", usable: controls.zoomable }
        ]

        T.AbstractButton {
            id: light

            required property var modelData

            width: controls.look.size
            height: controls.look.size
            enabled: modelData.usable
            Accessible.name: modelData.role === "close" ? "Close Window"
                : modelData.role === "minimize" ? "Minimize Window" : "Zoom Window"
            focusPolicy: Qt.TabFocus
            FocusRing {
                anchors.fill: parent
                visible: light.visualFocus
                radius: light.width / 2
            }

            onClicked: {
                const w = controls.Window.window;
                if (modelData.role === "close") {
                    controls.closeClicked();
                    if (controls.acts && w) w.close();
                } else if (modelData.role === "minimize") {
                    controls.minimizeClicked();
                    if (controls.acts && w) w.showMinimized();
                } else {
                    controls.zoomClicked();
                    if (controls.acts && w) {
                        if (w.visibility === Window.Maximized) w.showNormal(); else w.showMaximized();
                    }
                }
            }

            // Lit in its own colour with a ring of a deeper shade of it, or grey with a
            // grey ring in a window not in use (or when it cannot be used).
            readonly property bool lit: controls.windowActive && light.enabled

            background: Rectangle {
                radius: width / 2
                color: light.lit ? controls.tint(controls.look[light.modelData.role])
                                 : controls.tint(controls.look.inactive)
                border.width: controls.look.rimWidth
                border.color: light.lit ? controls.tint(controls.look[light.modelData.role + "Rim"])
                                        : controls.tint(controls.look.inactiveRim)

                Glyph {
                    anchors.centerIn: parent
                    // The marks fill the middle half of a glyph's square.
                    width: parent.width * controls.mark.span * 2
                    height: width
                    visible: controls.showsMarks && light.enabled && controls.windowActive
                    kind: light.modelData.mark
                    size: width
                    weight: Font.Bold
                    color: controls.colors[controls.mark.color]
                    opacity: controls.mark.opacity
                    Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
                }
            }
        }
    }
}

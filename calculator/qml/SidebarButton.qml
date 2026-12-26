import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The button beside the window buttons that shows and hides the history: the sidebar.left
// symbol on a round button of its own, 39 by 36, a shade darker than the glass with a light
// rim; while held or while the history shows, the grey of the kit's toolbar group button
// (its "selected" look, Tokens.windowLooks.groupButtons).
T.AbstractButton {
    id: control

    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.windowLooks.groupButtons[
        "medium." + (!enabled ? "disabled" : checked || down ? "selected" : "idle")]

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    // Checked while the history shows: the window says so, a click only asks.
    checkable: false
    focusPolicy: Qt.NoFocus
    implicitWidth: 39
    implicitHeight: 36

    contentItem: Item {
        Symbol {
            anchors.centerIn: parent
            kind: "sidebar"
            size: 24
            color: control.tint(control.look.symbol)
        }
    }

    background: Rectangle {
        radius: height / 2
        // In Light, where the picture shows none, the white of a button on glass.
        color: control.look.fill ? control.tint(control.look.fill)
                                 : control.dark ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.45)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, control.dark ? 0.14 : 0.3)
    }
}

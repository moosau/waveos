import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// One of an alert's buttons: a capsule filled with the accent (the alert's default
// button, Primary), a red wash (Destructive) or a calm control tint (Secondary).
T.Button {
    id: control

    // "primary", "secondary" or "destructive".
    property string kind: "secondary"
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var alertLook: Tokens.alertLooks
    readonly property var look: alertLook.buttons[kind]

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: Math.max(implicitBackgroundWidth, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: alertLook.stackedButtonHeight
    leftPadding: alertLook.buttonPadding
    rightPadding: alertLook.buttonPadding
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    scale: down ? 0.97 : 1.0
    Behavior on scale {
        NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
    }

    font.pixelSize: alertLook.buttonFont.size
    font.weight: alertLook.buttonFont.weight

    contentItem: Text {
        text: control.text
        font: control.font
        color: control.tint(control.look.label)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: SquircleRect {
        radius: height / 2
        color: control.tint(control.look.fill)
        opacity: control.down ? 0.88 : control.hovered ? 0.96 : 1.0

        Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }
}

import QtQuick
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// A dialog of the shell's own: the design system's Alert (its width, padding, spacing and
// Liquid Wave) in the middle of the screen, over everything, with the screen behind it
// dimmed a little. What is put in it is laid out from the top down: the picture, the text,
// any fields, the buttons; Alert.Heading, Alert.Message and Alert.Button are the design's
// for the text and the buttons. It grows into place when `shown` is set and fades away
// when it is cleared.
//
// The design's Alert takes only a title, a message and a list of labels; the shell's
// dialogs hold more (a release's notes, how far an update has got, fields to type into),
// so its content is laid out here from the same looks (Tokens.alertLooks).
Window {
    id: alert

    // Set, and the dialog is up.
    property bool shown: false
    property int panelWidth: D.Tokens.alertLooks.width
    // The screen behind is dimmed a little while it is up. Not for an About box, which
    // WaveOS shows over everything without dimming it.
    property bool shade: true
    default property alias content: column.data
    // It has just come up: the time to say where typing goes.
    signal raised
    // It has gone, and is out of sight.
    signal lowered

    // The title, in the design's alert title type.
    component Heading: Text {
        // Inside Words, within its padding.
        width: parent ? parent.width - (parent.leftPadding ?? 0) - (parent.rightPadding ?? 0) : implicitWidth
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        color: D.Tokens.colors.labelsPrimary
        font.pixelSize: D.Tokens.alertLooks.titleFont.size
        font.weight: D.Tokens.alertLooks.titleFont.weight
        lineHeight: D.Tokens.alertLooks.titleFont.lineHeight
        lineHeightMode: Text.FixedHeight
    }
    // What it says under the title.
    component Message: Text {
        // Inside Words, within its padding.
        width: parent ? parent.width - (parent.leftPadding ?? 0) - (parent.rightPadding ?? 0) : implicitWidth
        wrapMode: Text.WordWrap
        color: D.Tokens.colors.labelsPrimary
        font.pixelSize: D.Tokens.alertLooks.messageFont.size
        font.weight: D.Tokens.alertLooks.messageFont.weight
        lineHeight: D.Tokens.alertLooks.messageFont.lineHeight
        lineHeightMode: Text.FixedHeight
    }
    // The heading and the message, set in from the panel's sides as the design's are.
    component Words: Column {
        width: parent ? parent.width : implicitWidth
        leftPadding: D.Tokens.alertLooks.textPadding[3]
        rightPadding: D.Tokens.alertLooks.textPadding[1]
        bottomPadding: D.Tokens.alertLooks.textPadding[2]
        spacing: D.Tokens.alertLooks.textSpacing
    }
    // A button across the bottom: the design's push button at the alert buttons' height,
    // a capsule; `primary` is the one that goes ahead, filled with the accent.
    component Button: D.PushButton {
        property bool primary: false
        controlSize: D.Design.Large
        style: primary ? D.PushButton.Preferred : D.PushButton.Neutral
        windowActive: true
    }
    // The buttons, side by side, sharing the panel's width.
    component Buttons: Row {
        id: row
        // How many of them show.
        readonly property int shown: {
            let count = 0;
            for (const child of children) {
                if (child.visible) {
                    count++;
                }
            }
            return count;
        }
        readonly property real each: (width - Math.max(0, shown - 1) * spacing) / Math.max(1, shown)
        width: parent ? parent.width : implicitWidth
        spacing: D.Tokens.alertLooks.sideSpacing
    }

    visible: false
    color: "transparent"

    // A scope the window manager takes for a utility, not an ordinary window: it then
    // leaves the window's coming and going alone, which is shown here.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1

    onShownChanged: shown ? rise() : fall()
    Component.onCompleted: if (shown) rise()

    function rise() {
        visible = true;
        body.open();
        raised();
    }
    function fall() {
        if (!visible) {
            return;
        }
        body.close();
    }

    // The screen behind, dimmed while the dialog is up. The design's alert dims nothing
    // (WaveOS does not darken a window under its alert); a dialog over the whole desktop
    // does, a little.
    Rectangle {
        anchors.fill: parent
        visible: alert.shade
        color: Look.dialogShade
        opacity: body.opacity
    }

    D.Alert {
        id: body

        width: alert.panelWidth
        // Alone over the desktop, which the window manager blurs behind it.
        overWindow: false
        // The dialog comes and goes with `shown` alone; Escape is the content's to take.
        closePolicy: T.Popup.NoAutoClose
        // Always in this window, which is as large as the screen. Left to itself the design's
        // alert takes a window of its own when it is taller than the one it is in, as this one
        // still is not when it opens, and the window manager never shows that.
        popupType: T.Popup.Item

        contentItem: Column {
            id: column
            spacing: body.look.spacing
        }

        // It settles from a touch small to its size while it fades in: no overshoot, no
        // spring, and instant under Reduce Motion.
        enter: Transition {
            ParallelAnimation {
                NumberAnimation {
                    property: "scale"
                    from: 0.98; to: 1
                    duration: D.Motion.spatial
                    easing.type: D.Motion.outCubic
                }
                NumberAnimation {
                    property: "opacity"
                    from: 0; to: 1
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }
        // Going, it fades and shrinks a touch; the window is taken away when nothing of
        // it shows.
        exit: Transition {
            ParallelAnimation {
                NumberAnimation {
                    property: "opacity"
                    to: 0
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
                NumberAnimation {
                    property: "scale"
                    to: 0.98
                    duration: D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }

        onClosed: {
            alert.visible = false;
            alert.lowered();
        }
    }
}

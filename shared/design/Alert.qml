pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design

// An alert: the kit's Alert, on Medium Liquid Wave, with an icon, a title, a message, a
// checkbox to stop it being asked again, and its buttons (the kit's _Buttons) stacked one
// above the other or side by side. It is a modal popup: open() it, and it closes when a
// button is pressed, saying which in `buttonClicked`.
//
//     Alert {
//         title: "Save this message as a draft?"
//         message: "This message has not been sent and contains unsaved changes."
//         buttons: ["Save", "Don’t Save", "Cancel"]
//         destructiveButton: 1
//         onButtonClicked: index => ...
//     }
//
// The kit's alert has no suppression checkbox; the one here is the design's CheckBox in
// the alert's text column, as WaveOS lays it out.
T.Popup {
    id: control

    // How the buttons are laid out. Automatic is side by side for two buttons, stacked
    // for one or three and more, as the kit's two variants are.
    enum Layout {
        Automatic,
        Stacked,
        SideBySide
    }

    property string title
    property string message
    // The icon over the title, the kit's 64-point app icon, at the top left as WaveOS
    // has it on every alert: the program's own (AppIcon) unless a picture is given here,
    // or `iconName` names another of the icon theme.
    property url iconSource
    property string iconName: ""
    // Off for an alert with no icon at all.
    property bool showsIcon: true
    // The buttons' labels, in the order they are laid out: top to bottom when stacked,
    // left to right side by side.
    property var buttons: ["OK"]
    // The default button (Return presses it), filled with the accent; -1 for none.
    property int defaultButton: 0
    // The button that destroys something, drawn in red; -1 for none.
    property int destructiveButton: -1
    property int layout: Alert.Automatic
    property bool showsSuppression: false
    property string suppressionText: qsTr("Don’t ask again")
    property bool suppressed: false
    property bool dark: Tokens.dark
    // Whether the alert lies over its own window's content, as an app's alerts do: its
    // glass then has the window's background under it (LiquidWave.overWindow). A dialog
    // alone over the desktop, which the window manager does blur, sets this false.
    property bool overWindow: true

    signal buttonClicked(int index)

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.alertLooks
    readonly property bool sideBySide: layout === Alert.SideBySide
                                       || (layout === Alert.Automatic && buttons.length === 2)

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    function press(index) {
        buttonClicked(index);
        close();
    }

    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? (parent.height - height) / 2 : 0
    // An alert taller than the window it is over (a small document window's, now that it
    // has its icon) opens in a window of its own, which can reach past the window's edges,
    // rather than being cut off by them. A caller can still choose either.
    readonly property real panelHeight: implicitContentHeight + look.padding[0] + look.padding[2]
    popupType: !parent || !parent.Window.window || panelHeight <= parent.Window.window.height
               ? T.Popup.Item : T.Popup.Window
    // In a window of its own the alert keeps clear room round its glass for its shadow,
    // which the window would otherwise cut off at its square edges.
    readonly property real room: popupType === T.Popup.Window ? background.reach : 0
    width: look.width + 2 * room
    implicitHeight: panelHeight + 2 * room
    topInset: room
    rightInset: room
    bottomInset: room
    leftInset: room
    topPadding: look.padding[0] + room
    rightPadding: look.padding[1] + room
    bottomPadding: look.padding[2] + room
    leftPadding: look.padding[3] + room
    modal: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape
    // WaveOS does not darken a window under an alert.
    T.Overlay.modal: Item {}

    // WaveOS motion: a quiet fade and 98% settle, never a bounce.
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.spatial; easing.type: Motion.outCubic }
            NumberAnimation { property: "scale"; from: 0.97; to: 1; duration: Motion.spatial; easing.type: Motion.outCubic }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Motion.control; easing.type: Motion.outCubic }
    }

    contentItem: Column {
        spacing: control.look.spacing

        Keys.onReturnPressed: if (control.defaultButton >= 0) control.press(control.defaultButton)
        Keys.onEnterPressed: if (control.defaultButton >= 0) control.press(control.defaultButton)

        Item {
            visible: control.showsIcon && (control.iconSource.toString() !== "" || themeIcon.valid)
            width: parent.width
            height: control.look.iconSize

            Item {
                id: icon

                x: control.look.iconPadding[3]
                width: control.look.iconSize
                height: control.look.iconSize
                visible: false
                layer.enabled: true

                Image {
                    anchors.fill: parent
                    visible: control.iconSource.toString() !== ""
                    source: control.iconSource
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                }
                AppIcon {
                    id: themeIcon

                    anchors.fill: parent
                    visible: control.iconSource.toString() === ""
                    name: control.iconName
                }
            }
            // The icon with the kit's shadow, which follows the icon's own shape.
            MultiEffect {
                readonly property var drop: control.look.iconShadow[0]

                anchors.fill: icon
                source: icon
                shadowEnabled: true
                shadowColor: drop.color
                shadowHorizontalOffset: drop.x
                shadowVerticalOffset: drop.y
                blurMax: Math.ceil(drop.blur)
                shadowBlur: 1
            }
        }

        Column {
            width: parent.width
            leftPadding: control.look.textPadding[3]
            rightPadding: control.look.textPadding[1]
            bottomPadding: control.look.textPadding[2]
            spacing: control.look.textSpacing

            Text {
                width: parent.width - parent.leftPadding - parent.rightPadding
                text: control.title
                visible: text !== ""
                color: control.tint(control.look.title)
                font.pixelSize: control.look.titleFont.size
                font.weight: control.look.titleFont.weight
                lineHeight: control.look.titleFont.lineHeight
                lineHeightMode: Text.FixedHeight
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width - parent.leftPadding - parent.rightPadding
                text: control.message
                visible: text !== ""
                color: control.tint(control.look.message)
                font.pixelSize: control.look.messageFont.size
                font.weight: control.look.messageFont.weight
                lineHeight: control.look.messageFont.lineHeight
                lineHeightMode: Text.FixedHeight
                wrapMode: Text.Wrap
            }
            CheckBox {
                visible: control.showsSuppression
                controlSize: Design.Small
                dark: control.dark
                windowActive: true
                text: control.suppressionText
                checked: control.suppressed
                onToggled: control.suppressed = checked
            }
        }

        Grid {
            id: buttonGrid

            width: parent.width
            columns: control.sideBySide ? Math.max(1, control.buttons.length) : 1
            spacing: control.sideBySide ? control.look.sideSpacing : control.look.stackedSpacing

            Repeater {
                model: control.buttons

                AlertButton {
                    required property string modelData
                    required property int index

                    width: control.sideBySide
                           ? (buttonGrid.width - buttonGrid.spacing * (buttonGrid.columns - 1)) / buttonGrid.columns
                           : buttonGrid.width
                    height: control.sideBySide ? control.look.sideButtonHeight : control.look.stackedButtonHeight
                    text: modelData
                    dark: control.dark
                    kind: index === control.defaultButton ? "primary"
                        : index === control.destructiveButton ? "destructive"
                        : "secondary"
                    onClicked: control.press(index)
                }
            }
        }
    }

    background: LiquidWave {
        size: LiquidWave.Medium
        dark: control.dark
        radius: control.look.radius
        overWindow: control.overWindow
        // In a window of its own, the room round it lets clicks through.
        maskInput: control.room > 0
        // The alert's own shadow, deeper than the glass's.
        shadows: control.look.shadow
    }
}

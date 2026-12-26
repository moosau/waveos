import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSetup

// One of the looks, as a small desktop: its wallpaper, a menu bar, a window and a dock,
// in that look's colours. Auto shows both, light at the left and dark at the right.
// Ringed in the accent colour when it is the one chosen, and named under it by the
// design system's radio button, on when it is the one chosen.
Column {
    id: card

    required property string name
    // The look it shows, whatever look the system is in now.
    required property bool darkLook
    // Light by day and dark at night: the dark look over the right half.
    property bool automatic: false
    property bool chosen: false
    signal picked

    spacing: Look.lookCardLabelGap

    // A small desktop in one look. Its colours are the design system's palette for that
    // look, not the one in use. The sizes inside it are the drawing's own.
    component Desktop: Item {
        id: desktop
        required property bool dark
        readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
        readonly property string wallpaper: wallpapers.dynamic.length > 0 ? wallpapers.picture(wallpapers.dynamic[0], dark) : ""

        // Until the wallpaper is in.
        Rectangle {
            anchors.fill: parent
            color: desktop.dark ? desktop.colors.windowBackground : desktop.colors.accentsBlue
        }
        Image {
            anchors.fill: parent
            source: desktop.wallpaper.length > 0 ? "file://" + desktop.wallpaper : ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // The menu bar.
        Row {
            x: 8
            y: 5
            spacing: 5
            Repeater {
                model: [10, 22, 14, 16]
                Rectangle {
                    required property int modelData
                    width: modelData
                    height: 3
                    radius: 1.5
                    color: desktop.colors.labelsWhite
                    opacity: 0.85
                }
            }
        }
        // A window, with its sidebar and buttons.
        Rectangle {
            x: parent.width * 0.2
            y: parent.height * 0.2
            width: parent.width * 0.6
            height: parent.height * 0.5
            radius: 7
            color: desktop.colors.windowBackground
            clip: true

            Rectangle {
                width: parent.width * 0.32
                height: parent.height
                color: desktop.colors.fillsVibrantSecondary
            }
            Row {
                x: 6
                y: 6
                spacing: 3
                Repeater {
                    model: [desktop.colors.windowControlClose, desktop.colors.windowControlMinimize, desktop.colors.windowControlZoom]
                    Rectangle {
                        required property color modelData
                        width: 5
                        height: 5
                        radius: 2.5
                        color: modelData
                    }
                }
            }
            Column {
                x: parent.width * 0.32 + 10
                y: 12
                spacing: 6
                Repeater {
                    model: [0.5, 0.36, 0.44]
                    Rectangle {
                        required property real modelData
                        width: desktop.width * modelData * 0.5
                        height: 4
                        radius: 2
                        color: desktop.colors.labelsTertiary
                    }
                }
            }
        }
        // The dock: the large glass, with a few apps.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 6
            width: parent.width * 0.42
            height: 18
            radius: 6
            color: desktop.colors.glassLarge

            Row {
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: [desktop.colors.accentsBlue, desktop.colors.graysWhite, desktop.colors.accentsOrange,
                            desktop.colors.accentsGreen, desktop.colors.graysGray]
                    Rectangle {
                        required property color modelData
                        width: 11
                        height: 11
                        radius: 3
                        color: modelData
                    }
                }
            }
        }
    }

    Item {
        width: Look.lookCardWidth
        height: Look.lookCardHeight

        Item {
            id: picture
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Desktop {
                anchors.fill: parent
                dark: card.darkLook && !card.automatic
            }
            // Auto: the same desktop at night, over the right half.
            Item {
                visible: card.automatic
                x: parent.width / 2
                width: parent.width / 2
                height: parent.height
                clip: true

                Desktop {
                    x: -parent.x
                    width: picture.width
                    height: picture.height
                    dark: true
                }
            }
        }
        Rectangle {
            id: shape
            anchors.fill: parent
            radius: Look.lookCardRadius
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: picture
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        // The ring: the accent round the chosen one, a hairline round the others.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Look.lookCardRingGap
            radius: Look.lookCardRadius + Look.lookCardRingGap
            color: "transparent"
            border.width: card.chosen ? Look.lookCardRingChosen : Look.lookCardRingIdle
            border.color: card.chosen ? Tokens.colors.accent : Tokens.colors.separatorVibrant

            Behavior on border.color {
                ColorAnimation { duration: Look.quick }
            }
        }

        TapHandler {
            onTapped: card.picked()
        }
    }

    // Its name. Not checkable of its own: it shows the look chosen, which the card and it
    // both choose, so that it never keeps a check the look has moved away from. Return
    // goes on wherever the pointer was, so it takes no keyboard focus.
    RadioButton {
        anchors.horizontalCenter: parent.horizontalCenter
        text: card.name
        controlSize: Design.Large
        checkable: false
        checked: card.chosen
        focusPolicy: Qt.NoFocus
        // Setup is all that is on the screen, and the window keys go to.
        windowActive: true
        onClicked: card.picked()
    }
}

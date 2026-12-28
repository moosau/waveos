import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSettings

// One of the looks to choose between, as WaveOS offers Auto, Light and Dark: a small
// picture of the desktop in that look (the wallpaper, the menu bar, something selected,
// the corner of a window with its buttons) with its name under it. The one chosen is
// ringed in the accent colour and its name is bold.
Column {
    id: choice
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: name
    Accessible.checked: chosen
    Accessible.onPressAction: picked()
    Keys.onSpacePressed: picked()
    Keys.onReturnPressed: picked()
    TapHandler { onTapped: choice.picked() }
    required property string name
    property bool chosen: false
    // The look pictured, whatever look the system is in now.
    property bool darkLook: false
    // Light by day and dark at night: the dark look over the right half.
    property bool both: false
    signal picked

    topPadding: Look.lookTop
    spacing: Look.lookNameGap

    // The desktop in one look. Its colours are that look's palette, not the one in use.
    component Desk: Item {
        id: desk
        required property bool dark
        readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
        readonly property string wallpaper: wallpapers.picture(wallpapers.current, dark)

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: desk.colors.accentsBlue }
                GradientStop { position: 1; color: desk.colors.accentsIndigo }
            }
        }
        Image {
            anchors.fill: parent
            source: desk.wallpaper.length > 0 ? encodeURI("file://" + desk.wallpaper) : ""
            sourceSize: Qt.size(Look.lookWidth * 3, Look.lookHeight * 3)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // The menu bar, and a mark at its left.
        Rectangle {
            width: parent.width
            height: 7
            color: desk.colors.materialThin

            Rectangle {
                x: 4
                y: 2
                width: 3
                height: 3
                radius: 1.5
                color: desk.colors.labelsPrimary
            }
        }
        // Something selected, in the accent colour, on a pane of glass.
        Rectangle {
            x: 4
            y: 10
            width: 34
            height: 11
            radius: 3
            color: desk.colors.glassMedium

            Rectangle {
                x: 2
                y: 2.5
                width: 26
                height: 6
                radius: 2
                color: Tokens.colors.accent
            }
        }
        // The corner of a window, with its buttons.
        Rectangle {
            x: 21
            y: 26
            width: parent.width
            height: parent.height
            radius: 5
            color: desk.colors.windowBackground

            Row {
                x: 7
                y: 7
                spacing: 3.5
                Repeater {
                    model: [desk.colors.windowControlClose, desk.colors.windowControlMinimize, desk.colors.windowControlZoom]
                    Rectangle {
                        required property color modelData
                        width: 5
                        height: 5
                        radius: 2.5
                        color: modelData
                    }
                }
            }
        }
    }

    Item {
        width: Look.lookWidth
        height: Look.lookHeight

        // What the picture shows, cut to rounded corners below.
        Item {
            id: face
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Desk {
                anchors.fill: parent
                dark: choice.darkLook && !choice.both
            }
            // The same desktop at night, over the right half.
            Item {
                visible: choice.both
                x: Math.round(parent.width / 2)
                width: parent.width - x
                height: parent.height
                clip: true

                Desk {
                    x: -parent.x
                    width: face.width
                    height: face.height
                    dark: true
                }
            }
        }
        Rectangle {
            id: shape
            anchors.fill: parent
            radius: Look.lookRadius
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: face
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        // A faint line, so that a light picture does not run into a light window.
        Rectangle {
            anchors.fill: parent
            radius: Look.lookRadius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.labelsQuinary
            visible: !choice.chosen
        }
        // The ring around the one chosen, just outside the picture.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Look.chosenRing
            radius: Look.lookRadius + Look.chosenRing
            color: "transparent"
            border.width: Look.chosenRing
            border.color: Tokens.colors.accent
            visible: choice.chosen
        }
        FocusRing {
            anchors.fill: parent
            visible: choice.activeFocus
            radius: Look.lookRadius
        }

    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: choice.name
        color: choice.chosen ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
        font.pixelSize: Tokens.subheadlineRegular.pixelSize
        font.weight: choice.chosen ? Tokens.subheadlineEmphasized.weight : Font.Normal

    }
}

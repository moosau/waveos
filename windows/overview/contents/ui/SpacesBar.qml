import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents

// Overview's bar of desktops, along the top of the screen as WaveOS has it: a band of the
// wallpaper, blurred and lightened, with each desktop's name; with the pointer in it, it
// opens to show a picture of each (its wallpaper and windows), the one in use outlined in
// blue, and a round + at the right that adds a desktop. A click on a picture goes to that
// desktop.
//
// Measured off WaveOS's Overview (at 2880 x 1800, shown at 1440 x 900): the band 146 high open; the pictures 148 x 91, 27 from the top and 31 apart,
// their names 13 regular in the label colour, their middles 132 down; the + a round glass
// button 32 across, its middle 34 from the right edge and 73 down.
Item {
    id: bar

    property QtObject targetScreen
    property int shutHeight: 34
    property int openHeight: 146
    property bool shown: false
    property int animationDuration: 300

    signal chosen()

    readonly property int pictureWidth: 148
    readonly property real pictureHeight: Math.round(pictureWidth * targetScreen.geometry.height / targetScreen.geometry.width)
    readonly property int pictureGap: 31
    readonly property int pictureTop: 27
    readonly property int nameMiddle: 132
    readonly property real scaleDown: pictureWidth / targetScreen.geometry.width
    readonly property bool open: hover.hovered

    height: open ? openHeight : shutHeight
    Behavior on height {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    y: shown ? 0 : -height
    Behavior on y {
        NumberAnimation { duration: bar.animationDuration; easing.type: Easing.OutCubic }
    }
    clip: true

    HoverHandler {
        id: hover
    }

    // The band: the wallpaper behind it, blurred, under a light wash.
    KWinComponents.DesktopBackground {
        id: behind
        width: bar.targetScreen.geometry.width
        height: bar.targetScreen.geometry.height
        activity: KWinComponents.Workspace.currentActivity
        desktop: KWinComponents.Workspace.currentDesktop
        outputName: bar.targetScreen.name
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        source: behind
        width: behind.width
        height: behind.height
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.1
    }
    Rectangle {
        anchors.fill: parent
        color: Kirigami.Theme.backgroundColor
        opacity: 0.32
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.rgba(0, 0, 0, 0.08)
    }

    Row {
        id: desktops
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: bar.pictureGap

        Repeater {
            model: KWinComponents.Workspace.desktops

            Item {
                id: desktop
                required property QtObject modelData
                required property int index
                readonly property bool current: KWinComponents.Workspace.currentDesktop === modelData

                width: bar.pictureWidth
                height: bar.openHeight

                // Its picture: the wallpaper and its windows, small.
                Item {
                    id: frame
                    y: bar.pictureTop
                    width: bar.pictureWidth
                    height: bar.pictureHeight
                    opacity: bar.open ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation { duration: 150 }
                    }

                    Item {
                        anchors.fill: parent
                        clip: true

                        KWinComponents.DesktopBackground {
                            anchors.fill: parent
                            activity: KWinComponents.Workspace.currentActivity
                            desktop: desktop.modelData
                            outputName: bar.targetScreen.name
                        }
                        Repeater {
                            model: KWinComponents.WindowFilterModel {
                                activity: KWinComponents.Workspace.currentActivity
                                desktop: desktop.modelData
                                screenName: bar.targetScreen.name
                                windowModel: KWinComponents.WindowModel {}
                                minimizedWindows: false
                                windowType: ~KWinComponents.WindowFilterModel.Dock
                                    & ~KWinComponents.WindowFilterModel.Desktop
                                    & ~KWinComponents.WindowFilterModel.Notification
                                    & ~KWinComponents.WindowFilterModel.CriticalNotification
                            }
                            KWinComponents.WindowThumbnail {
                                wId: model.window.internalId
                                visible: !model.window.skipSwitcher && !model.window.skipTaskbar
                                x: (model.window.x - bar.targetScreen.geometry.x) * bar.scaleDown
                                y: (model.window.y - bar.targetScreen.geometry.y) * bar.scaleDown
                                width: model.window.width * bar.scaleDown
                                height: model.window.height * bar.scaleDown
                                z: model.window.stackingOrder
                            }
                        }
                    }
                    // The one in use: outlined in the accent blue.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: 4
                        color: "transparent"
                        border.width: 3
                        border.color: "#0a84ff"
                        visible: desktop.current
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            KWinComponents.Workspace.currentDesktop = desktop.modelData;
                            bar.chosen();
                        }
                    }
                }

                // Its name: under the picture when open, in the band's middle when shut.
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: bar.open ? bar.nameMiddle - height / 2 : (bar.shutHeight - height) / 2
                    Behavior on y {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }
                    text: desktop.modelData.name
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 13
                }
            }
        }
    }

    // +: a new desktop, after the others. A MouseArea, not a handler: it keeps the click from
    // the view's, which would leave Overview.
    Rectangle {
        visible: bar.open
        width: 32
        height: 32
        radius: 16
        x: parent.width - 34 - width / 2
        y: 73 - height / 2
        color: Qt.rgba(1, 1, 1, plus.containsMouse ? 0.7 : 0.5)
        border.width: 1.5
        border.color: Qt.rgba(0, 0, 0, 0.55)
        Rectangle {
            anchors.centerIn: parent
            width: 16
            height: 2
            radius: 1
            color: Qt.rgba(0, 0, 0, 0.75)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 2
            height: 16
            radius: 1
            color: Qt.rgba(0, 0, 0, 0.75)
        }
        MouseArea {
            id: plus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: KWinComponents.Workspace.createDesktop(KWinComponents.Workspace.desktops.length, "Desktop " + (KWinComponents.Workspace.desktops.length + 1))
        }
    }
}

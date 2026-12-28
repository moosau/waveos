pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

Window {
    id: about
    property var details: ({})
    width: Screen.width
    height: Screen.height
    title: qsTr("About WaveOS")
    color: "transparent"
    LayerShell.Window.scope: "waveos-about"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    property real offsetX: 0
    property real offsetY: 0
    // Use a stable coordinate space while dragging. Only the card accepts input.
    readonly property rect inputArea: Qt.rect(panel.x, panel.y, panel.width, panel.height)
    onInputAreaChanged: dockStore.setInputArea(about, inputArea)
    Component.onCompleted: dockStore.setInputArea(about, inputArea)
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                             | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand

    function open() {
        details = machine.systemDetails();
        show();
        requestActivate();
    }
    Shortcut { sequence: "Esc"; onActivated: about.hide() }
    D.KitShadow {
        anchors.fill: panel
        radius: panel.radius
        shadows: D.Tokens.windowShadow
    }
    D.GlassBackdrop {
        anchors.fill: panel
        radius: panel.radius
        active: !D.Design.reducedTransparency
    }
    D.SquircleRect {
        id: panel
        x: Math.round(Math.max(0, Math.min(about.width - width, (about.width - width) / 2 + about.offsetX)))
        y: Math.round(Math.max(Look.barHeight, Math.min(about.height - height, (about.height - height) / 2 + about.offsetY)))
        width: 262
        height: 442
        radius: D.Tokens.windowRadius
        color: D.Tokens.colors.textBackground
        opacity: D.Design.reducedTransparency ? 1 : 0.91
    }
    Item {
        anchors.fill: panel
        MouseArea {
            anchors.fill: parent
            property point grabbed
            onPressed: mouse => grabbed = Qt.point(mouse.x, mouse.y)
            onPositionChanged: mouse => {
                if (!pressed)
                    return;
                about.offsetX = panel.x + mouse.x - grabbed.x - (about.width - panel.width) / 2;
                about.offsetY = panel.y + mouse.y - grabbed.y - (about.height - panel.height) / 2;
            }
            onDoubleClicked: {
                about.offsetX = 0;
                about.offsetY = 0;
            }
        }
        D.WindowControls {
            x: 9
            y: 9
            acts: false
            minimizable: false
            zoomable: false
            windowActive: true
            onCloseClicked: about.hide()
        }
        Rectangle {
            y: 74
            anchors.horizontalCenter: parent.horizontalCenter
            width: 124
            height: 82
            radius: 4
            color: D.Tokens.darkColors.windowBackground
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 2
                gradient: Gradient {
                    GradientStop { position: 0; color: D.Tokens.colors.accentLabel }
                    GradientStop { position: 1; color: Qt.lighter(D.Tokens.colors.accentLabel, 1.6) }
                }
            }
            Rectangle {
                anchors.top: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: 152
                height: 5
                radius: 2
                gradient: Gradient {
                    GradientStop { position: 0; color: D.Tokens.lightColors.sidebarGlassInactive }
                    GradientStop { position: 1; color: D.Tokens.darkColors.sidebarGlassInactive }
                }
            }
        }
        Text {
            y: 201
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "WaveOS"
            font: D.Tokens.title1Emphasized
            color: D.Tokens.colors.labelsPrimary
        }
        Text {
            y: 232
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: about.details.host || ""
            elide: Text.ElideRight
            font: D.Tokens.bodyRegular
            color: D.Tokens.colors.labelsSecondary
        }
        Column {
            y: 265
            width: parent.width
            spacing: 5
            Repeater {
                model: [[qsTr("Processor"), "processor"], [qsTr("Memory"), "memory"],
                        [qsTr("Kernel"), "kernel"], [qsTr("Base release"), "release"]]
                Row {
                    required property var modelData
                    spacing: 9
                    Text {
                        width: 91
                        horizontalAlignment: Text.AlignRight
                        text: parent.modelData[0]
                        font: D.Tokens.bodyEmphasized
                        color: D.Tokens.colors.labelsPrimary
                    }
                    Text {
                        width: 150
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        text: about.details[parent.modelData[1]] || qsTr("Unavailable")
                        font: D.Tokens.bodyRegular
                        color: D.Tokens.colors.labelsSecondary
                    }
                }
            }
        }
        D.PushButton {
            y: 385
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("More Info…")
            onClicked: {
                about.hide();
                machine.openSettings("About");
            }
        }
    }
}

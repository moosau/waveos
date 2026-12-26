import QtQuick
import WaveOS.Design
import WaveOSFiles

// A button on Files's toolbar: the design system's ToolbarButton, its looks while the
// window is in use; in a window not in use its symbol grey and, alone, its capsule flat,
// as WaveOS's Files has them.
ToolbarButton {
    id: control

    property bool windowActive: Tokens.alwaysActive || Window.active

    readonly property color symbolColor: windowActive ? tint(look.symbol)
                                       : Look.ink(Look.toolbarInkInactive * (enabled ? 1 : 0.5))

    controlSize: Look.toolbarSize

    contentItem: Item {
        implicitWidth: control.symbolSize
        implicitHeight: control.symbolSize

        SymbolIcon {
            anchors.centerIn: parent
            width: control.symbolSize
            height: control.symbolSize
            source: control.icon.source
            color: control.symbolColor
        }
    }

    background: Item {
        CapsuleGlass {
            anchors.fill: parent
            visible: !control.grouped
            windowActive: control.windowActive
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            visible: control.look.fill !== null
            color: control.look.fill ? control.tint(control.look.fill) : "transparent"
        }
    }
}

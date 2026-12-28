pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import WaveOS.Design as D
import WaveOSShell

// The Batteries widget, as the design's: how charged this computer is (UPower, through the
// shell's `battery`) and each connected Bluetooth device that reports its charge (BlueZ,
// through `bluetooth`), each a ring round the device's picture, green, or red at 20% and
// under. With one battery the small one has its ring at the top and the charge large under
// it, as the design's does; with more, up to four rings two by two. The medium one has them in
// a row with the charge under each. With no battery at all it says so.
Item {
    id: batteries

    property string size: "small"
    property bool dimmed: false
    readonly property bool medium: size === "medium"

    // [{icon, percent, charging}], this computer first; four at most.
    readonly property var items: {
        const found = [];
        if (battery.present) {
            found.push({ icon: "computer-laptop-symbolic", percent: battery.percent, charging: battery.charging });
        }
        for (const device of bluetooth.devices) {
            if (device.connected && device.battery >= 0) {
                found.push({ icon: device.icon + "-symbolic", percent: device.battery, charging: false });
            }
        }
        return found.slice(0, 4);
    }
    readonly property color ink: dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    // A ring round a device's picture, filled as far as it is charged.
    component Ring: Item {
        id: ring
        property real diameter: 56
        property var item: ({})
        property bool dimmed: false
        readonly property real stroke: diameter * 0.1
        readonly property color fill: dimmed ? WidgetMetrics.widgetDimInk
            : (ring.item.percent || 0) <= 20 && !ring.item.charging ? WidgetMetrics.widgetBatteryLow : WidgetMetrics.widgetBatteryFull

        width: diameter
        height: diameter

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: WidgetMetrics.widgetBatteryTrack
                strokeWidth: ring.stroke
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathAngleArc {
                    centerX: ring.diameter / 2
                    centerY: ring.diameter / 2
                    radiusX: (ring.diameter - ring.stroke) / 2
                    radiusY: radiusX
                    startAngle: 0
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: ring.fill
                strokeWidth: ring.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: ring.diameter / 2
                    centerY: ring.diameter / 2
                    radiusX: (ring.diameter - ring.stroke) / 2
                    radiusY: radiusX
                    startAngle: -90
                    sweepAngle: 3.6 * Math.max(0, Math.min(100, ring.item.percent || 0))
                }
            }
        }
        D.SymbolIcon {
            anchors.centerIn: parent
            size: ring.diameter * 0.5
            color: ring.dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
            source: ring.item.icon ? "image://icon/" + ring.item.icon : ""
        }
    }

    // One battery, small: its ring at the top left and its charge large under it.
    Item {
        anchors.fill: parent
        visible: !batteries.medium && batteries.items.length === 1

        Ring {
            x: 16
            y: 16
            diameter: 58
            item: batteries.items[0] || ({})
            dimmed: batteries.dimmed
        }
        Text {
            x: 16
            y: parent.height - height - 10
            text: (batteries.items.length ? batteries.items[0].percent : 0) + "%"
            color: batteries.ink
            font.pixelSize: 44
            font.weight: Font.DemiBold
        }
    }

    // Two to four, small: two by two. Any number, medium: in a row, the charge under each.
    Repeater {
        model: batteries.medium || batteries.items.length > 1 ? batteries.items : []

        Item {
            id: slot
            required property var modelData
            required property int index
            readonly property real diameter: batteries.medium ? 62 : 56

            x: batteries.medium ? 22 + index * 82 : 18 + (index % 2) * 72
            y: batteries.medium ? 26 : 16 + Math.floor(index / 2) * 72
            width: diameter

            Ring {
                diameter: slot.diameter
                item: slot.modelData
                dimmed: batteries.dimmed
            }
            Text {
                visible: batteries.medium
                y: slot.diameter + 14
                width: slot.diameter
                horizontalAlignment: Text.AlignHCenter
                text: slot.modelData.percent + "%"
                color: batteries.ink
                font: WidgetMetrics.widgetBodyFont
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: batteries.items.length === 0
        text: "No Batteries"
        color: batteries.dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.7)
        font: WidgetMetrics.widgetBodyFont
    }
}

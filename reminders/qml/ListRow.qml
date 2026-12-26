import QtQuick
import WaveOS.Design
import WaveOSReminders

// A list in Reminders' sidebar: the design system's row, with a circle of the list's colour
// in place of a symbol, and how many reminders are left in it at the end.
SidebarItem {
    id: row

    required property var entry
    property int count: 0

    implicitHeight: Look.listPitch
    faintSelection: true
    leadCentre: Look.listIconCentre
    labelInset: Look.listNameX
    rightPadding: Look.listCountEnd
    font.pixelSize: Look.listNameSize
    text: entry.name
    detail: String(count)
    leading: Rectangle {
        width: Look.listIcon
        height: Look.listIcon
        radius: width / 2
        color: row.entry.color || "#007aff"
        SymbolIcon {
            anchors.centerIn: parent
            size: 14
            source: Look.sym("list")
            color: "white"
        }
    }
}

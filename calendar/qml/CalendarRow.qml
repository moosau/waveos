import QtQuick
import WaveOS.Design
import WaveOSCalendar

// A calendar in the sidebar: the design system's row, with a checkbox of the calendar's
// colour before its name, ticked while its events show. The one chosen takes Calendar's red;
// a subscription has the waves after it that mark a calendar read from the web.
SidebarItem {
    id: row

    required property var entry

    signal shownToggled()

    readonly property color color: row.entry.color || "#007aff"

    implicitHeight: Look.rowPitch
    faintSelection: true
    leadCentre: Look.checkCentre
    labelInset: Look.nameX
    text: entry.name
    selectionColor: Look.red
    trailingSymbol: entry.accountKind === "subscription" ? Look.sym("subscribed") : ""
    leading: Rectangle {
        width: Look.checkSize
        height: Look.checkSize
        radius: 3.5
        color: row.entry.selected ? row.color : "transparent"
        border.width: row.entry.selected ? 0 : 1.5
        border.color: row.color
        Glyph {
            anchors.centerIn: parent
            width: 10
            height: 10
            visible: row.entry.selected
            name: "check"
            color: "white"
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: row.shownToggled()
        }
    }
}

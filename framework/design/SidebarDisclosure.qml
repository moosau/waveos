import QtQuick
import WaveOS.Design

// The chevron that opens and closes part of a sidebar: a DisclosureTriangle (the kit's
// _Disclosure - Folder before a folder's icon, _Disclosure - Header at the end of a
// section's heading) with the sidebar's names for things and the room the sidebar's rows
// give it at their size. Pressing it turns `expanded` over.
DisclosureTriangle {
    id: control

    enum Kind {
        Folder,
        Header
    }

    property int kind: SidebarDisclosure.Folder
    property alias expanded: control.checked
    property int controlSize: Design.Medium
    // Whether pressing it turns `expanded` over itself. Off where what it belongs to
    // keeps `expanded` and turns it over on `clicked`.
    property bool toggles: true

    readonly property string kitSize: controlSize <= Design.Small ? "small" : controlSize === Design.Medium ? "medium" : "large"
    readonly property var sidebarLook: Tokens.sidebarLooks[kitSize + (kind === SidebarDisclosure.Header ? ".header" : ".folder")]

    style: kind === SidebarDisclosure.Header ? DisclosureTriangle.Header : DisclosureTriangle.Folder
    checkable: toggles
    focusPolicy: Qt.NoFocus
    implicitWidth: sidebarLook.disclosureWidth
    implicitHeight: sidebarLook.disclosureFont.lineHeight
}

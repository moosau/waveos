import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The heading of a group of a sidebar's items: the kit's Sidebars / Section Header, small
// bold grey type, a detail after it, and the disclosure that hides and shows the group at
// the end. Pressing the heading turns `expanded` over, as the disclosure does.
T.AbstractButton {
    id: control

    Accessible.name: text
    Accessible.description: [detail, expanded ? qsTr("Expanded") : qsTr("Collapsed")].filter(Boolean).join(", ")
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) control.click(); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) control.click(); }

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property string detail
    property bool expanded: true
    property bool showsDisclosure: true
    // The paler heading of Notes, Reminders and Passwords (black at 26%, where Files, Photos,
    // Music, Contacts and Calendar have 51%).
    property bool faint: false

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property string kitSize: controlSize <= Design.Small ? "small" : controlSize === Design.Medium ? "medium" : "large"
    readonly property var look: Tokens.sidebarLooks[kitSize + ".header"]

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    // Black at 51% in the window in use, or at 26%; in another fainter (0.28 of the label
    // colour).
    readonly property color titleColor: windowActive ? tint(faint ? Tokens.sidebarLooks.faint.title : look.title)
                                                     : tint(["labelsPrimary", faint ? 0.2 : 0.28])

    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: look.height
    topPadding: look.padding[0]
    rightPadding: look.padding[1]
    bottomPadding: look.padding[2]
    leftPadding: look.padding[3]
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    FocusRing {
        anchors.fill: parent
        visible: control.visualFocus
    }
    onClicked: expanded = !expanded

    font.pixelSize: look.titleFont.size
    font.weight: look.titleFont.weight

    contentItem: Item {
        implicitWidth: title.implicitWidth + detailText.implicitWidth + disclosure.implicitWidth
        implicitHeight: control.look.titleFont.lineHeight

        Text {
            id: title

            width: parent.width - (detailText.visible ? detailText.width : 0) - (disclosure.visible ? disclosure.width : 0)
            text: control.text
            font: control.font
            color: control.titleColor
            elide: Text.ElideRight
        }
        Text {
            id: detailText

            anchors.right: disclosure.visible ? disclosure.left : parent.right
            visible: control.detail !== ""
            text: control.detail
            color: control.tint(control.look.detail)
            font.pixelSize: control.look.detailFont.size
            font.weight: control.look.detailFont.weight
        }
        SidebarDisclosure {
            id: disclosure

            anchors.right: parent.right
            visible: control.showsDisclosure
            // WaveOS hides expanded section chevrons at rest and reveals them on hover;
            // collapsed sections keep their chevron visible so the hidden group is clear.
            opacity: control.hovered || control.visualFocus || !control.expanded ? 1 : 0
            kind: SidebarDisclosure.Header
            controlSize: control.controlSize
            dark: control.dark
            expanded: control.expanded
            toggles: false
            onClicked: control.expanded = !control.expanded
            Behavior on opacity {
                NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
            }
        }
    }
}

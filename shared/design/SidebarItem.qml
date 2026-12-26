import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A row of a sidebar: the kit's Sidebars / Item, or with `expandable` or a `level`, its
// Folder (a disclosure before the icon, set in by its level). Its symbol or picture, its
// label, and at the end a detail (a count, a badge's number). Its looks (default,
// selected, disabled) and its three sizes (Small, Medium, Large; Mini is Small and XL is
// Large) are the kit's, from Tokens.sidebarLooks.
//
// Selected (`highlighted`, as Qt's delegates have it) is a grey pill with the symbol in
// the accent; in a window not in use the symbol goes the label's colour (the kit has no
// such variant: WaveOS's behaviour, Tokens.sidebarLooks.inactiveSymbol).
T.ItemDelegate {
    id: control

    // As Settings > Appearance's Sidebar icon size has it, unless the sidebar says.
    property int controlSize: Design.sidebarSize
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    // The text at the end: a count, a badge's number.
    property string detail
    // Whether icon.source is a symbol, drawn in one colour (the kit's Symbol type), or a
    // picture in its own colours (its Image type).
    property bool iconIsSymbol: true
    // How large the symbol is drawn, in the middle of the room the size gives it: a volume's
    // in Disk Utility is smaller than its disk's.
    property real symbolSize: look.iconSize
    // A folder: a disclosure before the icon, and how far in the row is.
    property bool expandable: false
    property bool expanded: false
    property int level: 0
    // What stands before the name in place of a symbol or a picture: a calendar's checkbox,
    // a list's disc of its colour.
    property Component leading: null
    // Where an app's rows are not laid out as the kit's: the middle of what stands before the
    // name, and the name's start, from the row's edge; how high the pill is, never more than
    // the row (a Small sidebar's rows are lower). -1 is the design system's: the row's height.
    property real leadCentre: -1
    property real labelInset: -1
    property real pillHeight: -1
    // The pill fainter, as WaveOS draws it in the Store, Calendar, Contacts, Notes and
    // Reminders (black at 2%, where Files, Photos and Music have 4%).
    property bool faintSelection: false
    // The detail as a badge: bold, on a white capsule while the row is chosen (the App
    // Store's Updates).
    property bool detailBadge: false
    // A small symbol at the end, after the name (a calendar read from the web).
    property url trailingSymbol

    // Chosen as the pointer goes down, as a list in WaveOS chooses; and pressed with the other
    // button, for a menu on it.
    signal picked()
    signal menuWanted(Item item)
    // Pressed by assistive technology or from the program, a row is only clicked: chosen then.
    property bool pickedByPress: false
    onPressed: {
        pickedByPress = true;
        picked();
    }
    onCanceled: pickedByPress = false
    onClicked: {
        if (!pickedByPress)
            picked();
        pickedByPress = false;
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.WithinBounds
        onPressedChanged: if (pressed) control.menuWanted(control)
    }

    // Selected in the accent rather than the kit's grey pill, while the window is in use:
    // Settings' sidebar (the row white on the accent, a shade deeper than the accent
    // itself: (7,89,214) for an accent of (11,112,247)). Files's
    // and most sidebars keep the grey.
    property bool accentSelection: false
    // The colour a chosen row's name and symbol take, as Files's do the accent, Notes' its
    // yellow and Music's its red. Its grey pill stays the kit's. Transparent iconColor keeps
    // the kit's (a folder in Notes stays yellow while the row is not chosen).
    property color selectionColor: colors.accentLabel
    property color iconColor: "transparent"

    readonly property bool accented: accentSelection && highlighted && windowActive && enabled
    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property string kitSize: controlSize <= Design.Small ? "small" : controlSize === Design.Medium ? "medium" : "large"
    readonly property var look: Tokens.sidebarLooks[[kitSize, iconIsSymbol ? "symbol" : "image",
        !enabled ? "disabled" : highlighted ? "selected" : "default"].join(".")]
    readonly property var folder: Tokens.sidebarLooks[kitSize + ".folder"]
    readonly property var pill: faintSelection ? Tokens.sidebarLooks.faint.fill : look.fill
    readonly property bool inTree: expandable || level > 0

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    function fade(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // In the window in use the name and symbol are the look's (black at 90%), or, chosen, in
    // selectionColor; in another they go grey (0.51 and 0.50 of the label colour).
    readonly property color labelColor: accented ? tint(["labelsWhite", 1])
                                              : highlighted && enabled
                                              ? (windowActive ? selectionColor : fade(selectionColor, 0.7))
                                              : windowActive ? tint(look.label) : tint(["labelsPrimary", 0.51])
    readonly property color symbolColor: iconColor.a > 0 ? iconColor
                                               : accented ? tint(["labelsWhite", 1])
                                               : highlighted && enabled
                                               ? (windowActive ? selectionColor : fade(selectionColor, 0.7))
                                               : windowActive && look.symbol ? tint(look.symbol) : tint(["labelsPrimary", 0.50])
    readonly property color detailColor: accented ? tint(["labelsWhite", 0.75])
                                                  : detailBadge ? tint(["labelsSecondary", 1])
                                                  : tint(control.look.detail)

    implicitWidth: leftInset + rightInset + leftPadding + implicitContentWidth + rightPadding
    implicitHeight: look.height
    // The pill is set in from the sidebar's edges and fills the row's height, as Files's,
    // Photos' and Music's do (32 high, measured); the content is set in from the
    // pill's.
    leftInset: look.inset
    rightInset: look.inset
    topInset: pillHeight >= 0 ? Math.max(0, (height - pillHeight) / 2) : 0
    bottomInset: topInset
    leftPadding: look.inset + (inTree ? folder.padding[3] + level * folder.indent + folder.disclosureWidth + folder.spacing
                                      : look.padding[3])
    rightPadding: look.inset + look.padding[1]
    topPadding: 0
    bottomPadding: 0
    spacing: inTree ? folder.spacing : look.spacing
    hoverEnabled: true

    font.pixelSize: look.font.size
    font.weight: Tokens.textWeight(look.font.size, look.font.weight)
    font.letterSpacing: Tokens.textSpacing(look.font.size)

    // The folder's disclosure.
    indicator: SidebarDisclosure {
        x: control.look.inset + control.folder.padding[3] + control.level * control.folder.indent
        anchors.verticalCenter: parent.verticalCenter
        visible: control.expandable
        kind: SidebarDisclosure.Folder
        controlSize: control.controlSize
        dark: control.dark
        expanded: control.expanded
        toggles: false
        onClicked: control.expanded = !control.expanded
    }

    contentItem: Item {
        implicitWidth: lead.width + control.spacing + label.implicitWidth
                       + (detailText.visible ? control.spacing + detailText.implicitWidth : 0)
                       + (trailing.visible ? control.spacing + trailing.width : 0)
        implicitHeight: control.look.font.lineHeight
        opacity: control.look.opacity

        Item {
            id: lead

            anchors.verticalCenter: parent.verticalCenter
            x: control.leadCentre >= 0 ? control.leadCentre - control.leftPadding - width / 2 : 0
            width: custom.active ? custom.width : control.look.iconSize
            height: custom.active ? custom.height : control.look.iconSize
            visible: custom.active || control.icon.source.toString() !== ""

            Loader {
                id: custom
                active: control.leading !== null
                sourceComponent: control.leading
            }

            SymbolIcon {
                anchors.centerIn: parent
                width: control.symbolSize
                height: control.symbolSize
                visible: !custom.active && control.iconIsSymbol && source.toString() !== ""
                source: control.icon.source
                color: control.symbolColor
            }
            Image {
                anchors.fill: parent
                visible: !custom.active && !control.iconIsSymbol
                source: control.icon.source
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
            }
        }
        Text {
            id: label

            x: control.labelInset >= 0 ? control.labelInset - control.leftPadding
                                       : lead.visible ? lead.x + lead.width + control.spacing : 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - (detailText.visible ? detailText.width + control.spacing : 0)
                   - (trailing.visible ? trailing.width + control.spacing : 0)
            text: control.text
            font: control.font
            color: control.labelColor
            elide: Text.ElideRight
        }
        Text {
            id: detailText

            anchors.right: trailing.visible ? trailing.left : parent.right
            anchors.rightMargin: trailing.visible ? control.spacing : 0
            anchors.verticalCenter: parent.verticalCenter
            visible: control.detail !== ""
            text: control.detail
            font.pixelSize: control.font.pixelSize
            font.weight: control.detailBadge ? Font.DemiBold : control.font.weight
            font.letterSpacing: control.font.letterSpacing
            color: control.detailColor

            Rectangle {
                z: -1
                anchors.centerIn: parent
                visible: control.detailBadge && control.highlighted
                width: Math.max(23, parent.implicitWidth + 12)
                height: Math.min(21, control.height - 4)
                radius: height / 2
                color: control.dark ? Qt.rgba(1, 1, 1, 0.16) : "white"
            }
        }
        SymbolIcon {
            id: trailing

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: source.toString() !== ""
            size: 14
            source: control.trailingSymbol
            color: control.tint(["labelsSecondary", 1])
        }
    }

    background: SquircleRect {
        radius: control.look.radius
        visible: control.accented || control.look.fill !== null || (control.hovered && control.enabled)
        // WaveOS: the ordinary selection is the accent-soft pill; hover is a quiet control
        // wash. Deeper accentSelection stays as apps such as Settings ask for it.
        color: control.accented ? Qt.darker(control.colors.accent, control.dark ? 1.25 : 1.16)
             : control.look.fill
             ? (control.look.fill[0] === "accentSoft"
                ? Qt.rgba(control.selectionColor.r, control.selectionColor.g, control.selectionColor.b,
                          (control.dark ? 0.22 : 0.14) * (control.windowActive ? 1 : 0.5))
                : control.tint([control.pill[0], control.pill[1] * (control.windowActive ? 1 : 0.5)]))
             : control.hovered && control.enabled
             ? control.tint(["controlFill", control.dark ? 0.06 : 0.04])
             : "transparent"

        Behavior on color { ColorAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }
    }
}

import QtQuick
import WaveOS.Design

// What starts a settings row: the kit's Leading Accessories, its title and, under it,
// a subtitle, after an optional checkbox, disclosure chevron and coloured icon tile (the
// kit's Checkbox + Icon and Disclosure + Icon variants). FormRow uses one.
Row {
    id: accessory

    property string title
    property string subtitle
    // A coloured tile with a white symbol (AccessoryIcon) before the title.
    property url iconSource
    property string iconColorName: "accentsBlue"
    property int iconSize: AccessoryIcon.Small
    // Or an app's own icon, in its colours, as large as a large tile: WaveOS lists apps so
    // (Notifications' Application Notifications).
    property url appIcon
    // A checkbox before everything, and whether it is checked.
    property bool checkable: false
    property bool checked: false
    // A disclosure chevron before everything, and whether it is open.
    property bool disclosable: false
    property bool disclosed: false
    property bool dark: Tokens.dark
    // How wide it may be: the title and subtitle are kept within it, a subtitle too long
    // for it wrapping onto more lines (subtitleWraps) or cut short with an ellipsis (off).
    // Unset (-1), they are as wide as their text. FormRow sets it to the room it has.
    property real availableWidth: -1
    property bool subtitleWraps: true
    // How tall the title and subtitle are, without the icon: more than a line once wrapped.
    readonly property real textHeight: texts.implicitHeight

    signal toggled(bool checked)
    signal disclosureClicked()

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    // From the icon to the name 10, or 6 after a checkbox and icon, with 8 between those two.
    spacing: checkable ? look.checkedSpacing : look.leadingSpacing

    CheckBox {
        anchors.verticalCenter: parent.verticalCenter
        rightPadding: accessory.look.checkboxSpacing - accessory.look.checkedSpacing
        visible: accessory.checkable
        dark: accessory.dark
        checked: accessory.checked
        onToggled: accessory.toggled(checked)
    }
    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        visible: accessory.disclosable
        width: accessory.look.chevronWidth
        height: accessory.look.chevronFont.lineHeight
        kind: accessory.disclosed ? "chevronDown" : "chevronRight"
        size: accessory.look.chevronFont.size
        weight: accessory.look.chevronFont.weight
        color: accessory.tint(accessory.look.chevron)

        TapHandler {
            onTapped: accessory.disclosureClicked()
        }
    }
    Image {
        anchors.verticalCenter: parent.verticalCenter
        visible: accessory.appIcon.toString() !== ""
        width: Tokens.formLooks.icons.large.size
        height: width
        sourceSize: Qt.size(2 * width, 2 * height)
        source: accessory.appIcon
        asynchronous: true
    }
    AccessoryIcon {
        anchors.verticalCenter: parent.verticalCenter
        visible: accessory.iconSource.toString() !== ""
        size: accessory.iconSize
        source: accessory.iconSource
        colorName: accessory.iconColorName
        dark: accessory.dark
    }
    Column {
        id: texts
        anchors.verticalCenter: parent.verticalCenter
        // As wide as the longer text, within the room left after what comes before it.
        readonly property real natural: Math.max(titleText.implicitWidth, subtitleText.visible ? subtitleText.implicitWidth : 0)

        width: accessory.availableWidth < 0 ? natural : Math.max(0, Math.min(natural, accessory.availableWidth - x))
        spacing: accessory.look.titleSpacing

        Text {
            id: titleText

            width: parent.width
            // A title too long for the row goes onto a second line, as WaveOS's System
            // Settings sets Lock Screen's "Require password after screen saver begins or
            // display is turned off", and only past that is cut short.
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: accessory.title
            color: accessory.tint(accessory.look.title)
            font.pixelSize: accessory.look.titleFont.size
            font.weight: Tokens.textWeight(accessory.look.titleFont.size, accessory.look.titleFont.weight)
            font.letterSpacing: Tokens.textSpacing(accessory.look.titleFont.size)
            lineHeight: accessory.look.titleFont.lineHeight
            lineHeightMode: Text.FixedHeight
        }
        Text {
            id: subtitleText

            visible: accessory.subtitle !== ""
            width: parent.width
            wrapMode: accessory.subtitleWraps ? Text.Wrap : Text.NoWrap
            elide: accessory.subtitleWraps ? Text.ElideNone : Text.ElideRight
            text: accessory.subtitle
            color: accessory.tint(accessory.look.subtitle)
            font.pixelSize: accessory.look.subtitleFont.size
            font.weight: Tokens.textWeight(accessory.look.subtitleFont.size, accessory.look.subtitleFont.weight)
            font.letterSpacing: Tokens.textSpacing(accessory.look.subtitleFont.size)
            lineHeight: accessory.look.subtitleFont.lineHeight
            lineHeightMode: Text.FixedHeight
        }
    }
}

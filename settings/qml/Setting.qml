import QtQuick
import WaveOS.Design
import WaveOSSettings

// One setting in a group: the design system's FormRow (its name, a second line, an icon
// tile at the start; its control at the end), at Settings' height rather than the
// kit's form's (Look.rowHeight). A row with no control of its own can show its value at the
// end, as the kit's Trailing Accessory label. A row that leads to another page (`opens`)
// ends in a chevron, as Settings' General list does, and pressing anywhere on it
// says so with activated().
FormRow {
    id: row

    // Shown at the end when the row has no control of its own.
    property string value: ""
    // Ends in a chevron, and the whole row can be pressed.
    property bool opens: false
    // How a service or a connection is doing, as WaveOS writes it under the name in
    // Network and Wi-Fi: a dot, green when "on", grey when "off", red when "not", then
    // `statusText`. The dot is drawn here, before the second line, which is set in to make
    // room for it, as no interface font has a circle to write it with.
    property string status: ""
    property string statusText: ""

    signal activated

    // The tallest of what is at the end (a slider with its ends named, pictures to choose
    // from), which the row grows round.
    readonly property real tallest: {
        let most = 0;
        for (let i = 0; i < content.length; ++i) {
            const item = content[i];
            if (item && item.visible && item.height !== undefined)
                most = Math.max(most, item.height);
        }
        return most;
    }

    // 37.5; 43 with an icon tile; 52 with a second line, 53 with both; taller
    // round a tall control, with Settings' room above and below it (a row with a
    // slider is 50); taller round a title or subtitle that has wrapped, with the room a
    // line of text has above and below it in a row.
    height: visible ? Math.max(subtitle !== "" ? (iconSource.toString() !== "" || appIcon.toString() !== "" ? Look.rowHeightDetailIcon : Look.rowHeightDetail)
                               : iconSource.toString() !== "" || appIcon.toString() !== "" ? Look.rowHeightIcon : Look.rowHeight,
                               tallest + 2 * Look.rowControlPadding,
                               tall ? implicitHeight : leadingHeight + 2 * Look.rowTextPadding) : 0

    subtitle: status !== "" ? Look.statusIndent + statusText : ""

    TrailingAccessory {
        visible: row.value !== "" || row.opens
        kind: row.opens ? TrailingAccessory.Disclosure : TrailingAccessory.Label
        text: row.value
        onClicked: row.activated()
    }

    // On the row itself, not among what is at its end.
    resources: [
        Rectangle {
            parent: row
            visible: row.status !== ""
            x: row.iconSource.toString() !== ""
               ? Tokens.formLooks.icons[row.iconSize === AccessoryIcon.Large ? "large" : "small"].size + Tokens.formLooks.leadingSpacing
               : 0
            y: row.height / 2 + (Tokens.formLooks.titleFont.lineHeight + Tokens.formLooks.titleSpacing) / 2 - height / 2
            width: Look.statusDot
            height: Look.statusDot
            radius: width / 2
            color: row.status === "on" ? Tokens.colors.accentsGreen
                 : row.status === "off" ? Tokens.colors.labelsTertiary
                 : Tokens.colors.accentsRed
        },
        TapHandler {
            enabled: row.opens
            onTapped: row.activated()
        }
    ]
}

import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A row of chips, to narrow what is listed to one of them; the one chosen is the
// accent, and choosing it again lets go of it. Where they all fit, `fill` spreads
// them across the row, as Files' are.
ListView {
    id: chipRow
    signal restoreFocus()
    // How wide a chip's words are.
    FontMetrics {
        id: chipMetrics
        font.pixelSize: Look.searchKindTextSize
        font.letterSpacing: D.Tokens.textSpacing(Look.searchKindTextSize)
    }

    property string chosen
    property bool fill: false
    signal choose(string name)
    // How much a row that is to fill, but whose words are too wide for it, sets them
    // smaller so that all of it shows: never below Look.searchKindSmallest.
    readonly property real squeeze: {
        const names = model || [];
        if (!fill || names.length === 0 || width <= 0) {
            return 1;
        }
        let words = 0;
        for (const name of names) {
            words += chipMetrics.advanceWidth(name);
        }
        const room = width - (names.length - 1) * spacing - names.length * 2 * Look.searchKindPadding;
        return Math.max(Look.searchKindSmallest / Look.searchKindTextSize, Math.min(1, room / words));
    }
    function naturalWidth(name) {
        return Math.max(Look.searchKindMinWidth, Math.ceil(chipMetrics.advanceWidth(name) * squeeze) + 2 * Look.searchKindPadding);
    }
    readonly property real natural: {
        let sum = 0;
        const names = model || [];
        for (const name of names) {
            sum += naturalWidth(name);
        }
        return sum + Math.max(0, names.length - 1) * spacing;
    }
    readonly property real extra: fill && count > 0 && natural < width ? (width - natural) / count : 0

    height: Look.searchKindHeight
    orientation: ListView.Horizontal
    spacing: Look.searchKindSpacing
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    delegate: Item {
        id: chip
        required property string modelData
        readonly property bool chosen: chipRow.chosen === modelData

        width: chipRow.naturalWidth(modelData) + chipRow.extra
        height: chipRow.height

        D.SquircleRect {
            anchors.fill: parent
            radius: Look.searchKindRadius
            color: chip.chosen ? D.Tokens.colors.accent : Look.searchKindFill
        }
        D.SquircleRect {
            anchors.fill: parent
            radius: Look.searchKindRadius
            color: Look.searchQuiet
            visible: chipPointer.hovered && !chip.chosen
        }
        Text {
            anchors.centerIn: parent
            text: chip.modelData
            color: chip.chosen ? D.Tokens.colors.labelsWhite : Look.searchKindText
            font.pixelSize: Look.searchKindTextSize * chipRow.squeeze
            font.letterSpacing: D.Tokens.textSpacing(Look.searchKindTextSize)
        }
        HoverHandler {
            id: chipPointer
        }
        TapHandler {
            onTapped: {
                chipRow.choose(chip.chosen ? "" : chip.modelData);
                chipRow.restoreFocus();
            }
        }
    }
}

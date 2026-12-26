import QtQuick
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// One of the sizes at the top of a widget's menu, as the design has them: ticked for the
// size the widget is, and there only when its kind comes in more than one. widgetMenu says
// which widget it is for: `widget` ({kind, column, row, size}) and its kind's `sizes`.
DropMenuItem {
    id: entry

    required property var widgetMenu
    required property string size
    signal chosen()

    readonly property bool current: widgetMenu.widget !== null && widgetMenu.widget !== undefined
                                    && (widgetMenu.widget.size || "small") === size

    present: widgetMenu.sizes.length > 1 && widgetMenu.sizes.indexOf(size) >= 0
    text: Catalog.sizeName(size)
    checkable: true
    checked: current
    onTriggered: {
        entry.chosen();
        // A click ticks the entry by itself, which ends the binding above; it is put back.
        checked = Qt.binding(() => entry.current);
    }
}

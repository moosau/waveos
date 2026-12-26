pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFontBook

// The list view: the families at the left, each opening to its typefaces, and the preview of
// the one chosen beside them (PreviewPane). Choosing a family previews all its typefaces;
// choosing a typeface, that one.
Item {
    id: view

    required property var host

    // The families opened, by name.
    property var opened: ({})
    // -1: the whole family; otherwise the typeface chosen.
    property int styleShown: -1

    readonly property var rows: {
        const list = [];
        for (const f of host.shownFamilies) {
            list.push({ kind: "family", family: f.family, entry: f, style: -1 });
            if (opened[f.family]) {
                for (let i = 0; i < f.styles.length; i++)
                    list.push({ kind: "style", family: f.family, entry: f, style: i });
            }
        }
        return list;
    }
    function toggle(family) {
        const next = Object.assign({}, opened);
        next[family] = !next[family];
        opened = next;
    }

    Component.onCompleted: {
        if (host.selectedFamily === "" && host.shownFamilies.length > 0)
            host.select(host.shownFamilies[0].family, 0);
        const at = rows.findIndex(r => r.family === host.selectedFamily);
        if (at >= 0)
            Qt.callLater(() => families.positionViewAtIndex(at, ListView.Center));
    }

    ListView {
        id: families
        width: Look.listWidth
        height: parent.height
        clip: true
        topMargin: 8
        bottomMargin: 8
        boundsBehavior: Flickable.StopAtBounds
        model: view.rows
        focus: true
        T.ScrollBar.vertical: ScrollBar {}
        Keys.onUpPressed: move(-1)
        Keys.onDownPressed: move(1)
        Keys.onRightPressed: if (!view.opened[view.host.selectedFamily]) view.toggle(view.host.selectedFamily)
        Keys.onLeftPressed: if (view.opened[view.host.selectedFamily]) { view.toggle(view.host.selectedFamily); view.styleShown = -1; }
        function move(by) {
            const at = view.rows.findIndex(r => r.family === view.host.selectedFamily && r.style === view.styleShown);
            const next = Math.max(0, Math.min(view.rows.length - 1, at + by));
            const row = view.rows[next];
            if (!row)
                return;
            view.styleShown = row.style;
            view.host.select(row.family, Math.max(0, row.style));
            positionViewAtIndex(next, ListView.Contain);
        }

        delegate: ListItem {
            id: row
            required property var modelData
            required property int index
            width: families.width
            text: modelData.kind === "family" ? modelData.family : modelData.entry.styles[modelData.style].style
            level: modelData.kind === "style" ? 1 : 0
            expandable: modelData.kind === "family" && modelData.entry.count > 1
            expanded: view.opened[modelData.family] === true
            onExpandedChanged: if (expanded !== (view.opened[modelData.family] === true)) view.toggle(modelData.family)
            highlighted: view.host.selectedFamily === modelData.family && view.styleShown === modelData.style
            onClicked: {
                families.forceActiveFocus();
                view.styleShown = modelData.style;
                view.host.select(modelData.family, Math.max(0, modelData.style));
            }
            onDoubleClicked: if (modelData.kind === "family") view.toggle(modelData.family)

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: {
                    view.host.select(row.modelData.family, Math.max(0, row.modelData.style));
                    familyMenu.family = row.modelData.entry;
                    familyMenu.popup();
                }
            }
        }
    }

    Rectangle {
        x: families.width
        width: 1
        height: parent.height
        color: Tokens.colors.fillsOpaqueTertiary
    }

    PreviewPane {
        x: families.width + 1
        width: parent.width - x
        height: parent.height
        host: view.host
        family: view.host.familyEntry
        styleIndex: view.styleShown
    }

    FamilyMenu {
        id: familyMenu
        host: view.host
    }
}

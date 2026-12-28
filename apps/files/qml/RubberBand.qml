import QtQuick
import WaveOS.Design
import WaveOSFiles

// The room of a view between its items, under them: a click there selects nothing, a
// drag draws a selection rectangle over the items (with Ctrl or Shift, adding to what is
// selected), scrolling when it reaches the view's edge; a right click shows the folder's
// menu, and files dropped there go into the folder.
//
// The view's delegates say they are items with `isFileCell` and give `hitRect()` (in the
// view's content) and their `index`.
MouseArea {
    id: band

    required property Flickable view
    required property FolderModel folder
    required property FileBrowser host
    // Where files dropped here go: the folder shown.
    property string dropUrl: host.targetFolder()

    property point start
    property point last
    property var base: []
    property bool banding: false

    parent: view.contentItem
    z: -1
    x: view.originX - view.leftMargin
    y: view.originY - view.topMargin
    width: Math.max(view.width, view.contentWidth + view.leftMargin + view.rightMargin)
    height: Math.max(view.height, view.contentHeight + view.topMargin + view.bottomMargin)
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true

    function update() {
        const at = view.mapToItem(band, last.x, last.y);
        const r = Qt.rect(Math.min(start.x, at.x), Math.min(start.y, at.y), Math.abs(at.x - start.x), Math.abs(at.y - start.y));
        rubber.x = r.x;
        rubber.y = r.y;
        rubber.width = r.width;
        rubber.height = r.height;
        const hits = base.slice();
        const kids = view.contentItem.children;
        for (let i = 0; i < kids.length; ++i) {
            const cell = kids[i];
            if (!cell.isFileCell || !cell.visible)
                continue;
            const h = cell.hitRect();
            const hx = h.x - band.x;
            const hy = h.y - band.y;
            if (hx < r.x + r.width && hx + h.width > r.x && hy < r.y + r.height && hy + h.height > r.y) {
                if (hits.indexOf(cell.index) < 0)
                    hits.push(cell.index);
            }
        }
        folder.selectRows(hits, false);
    }

    onPressed: (mouse) => {
        view.forceActiveFocus();
        if (mouse.button === Qt.RightButton) {
            host.showBackgroundMenu(folder, mapToItem(null, mouse.x, mouse.y));
            return;
        }
        base = [];
        if (mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) {
            for (let row = 0; row < folder.count; ++row)
                if (folder.isSelected(row))
                    base.push(row);
        } else {
            folder.clearSelection();
        }
        start = Qt.point(mouse.x, mouse.y);
        last = mapToItem(view, mouse.x, mouse.y);
        banding = false;
    }
    onPositionChanged: (mouse) => {
        if (!pressed || !(pressedButtons & Qt.LeftButton))
            return;
        last = mapToItem(view, mouse.x, mouse.y);
        if (!banding && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) < 3)
            return;
        banding = true;
        update();
    }
    onReleased: banding = false
    onCanceled: banding = false

    Rectangle {
        id: rubber
        visible: band.banding
        color: Qt.rgba(Tokens.colors.labelsPrimary.r, Tokens.colors.labelsPrimary.g, Tokens.colors.labelsPrimary.b, 0.08)
        border.width: 1
        border.color: Qt.rgba(Tokens.colors.labelsPrimary.r, Tokens.colors.labelsPrimary.g, Tokens.colors.labelsPrimary.b, 0.3)
    }

    // Scrolls while the rectangle is dragged past the top or the bottom.
    Timer {
        interval: 16
        repeat: true
        running: band.banding
        onTriggered: {
            const top = band.view.topMargin + 16;
            const bottom = band.view.height - 16;
            let step = 0;
            if (band.last.y < top)
                step = -Math.min(24, (top - band.last.y) / 2 + 2);
            else if (band.last.y > bottom)
                step = Math.min(24, (band.last.y - bottom) / 2 + 2);
            if (step === 0)
                return;
            const lowest = band.view.originY - band.view.topMargin;
            const highest = Math.max(lowest, band.view.originY + band.view.contentHeight + band.view.bottomMargin - band.view.height);
            band.view.contentY = Math.max(lowest, Math.min(highest, band.view.contentY + step));
            band.update();
        }
    }

    DropArea {
        anchors.fill: parent
        enabled: band.dropUrl !== ""
        onEntered: (drag) => {
            if (!drag.hasUrls)
                drag.accepted = false;
        }
        onDropped: (drop) => {
            FileOps.drop(drop.urls.map(u => u.toString()), band.dropUrl, drop.proposedAction === Qt.LinkAction ? 3 : 0);
            band.host.expectArrival = true;
            drop.accept(Qt.CopyAction);
        }
    }
}

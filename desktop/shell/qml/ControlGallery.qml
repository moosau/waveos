import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The panel of Control Center's edit mode, to the left of its tiles, as the design has it: a
// search field and the categories of controls down the side, and beside them every control
// there is, at the size it takes in Control Center with its name under it, drawn live as
// WaveOS's are. A control is dragged from here into Control Center's grid, or clicked to go
// at its end; one already there is shown as it is but cannot be added again. Done, at the
// foot, leaves the edit mode. Measured on the design (Look's controlEdit figures).
Item {
    id: gallery

    // Control Center's window: what there is (its catalog), what is placed, and the
    // edit's doings.
    property var center
    // Edit mode is open.
    property bool shown: false
    // The category chosen in the sidebar; "" for All Controls.
    property string category: ""
    readonly property string query: field.text.trim().toLowerCase()

    readonly property D.Palette colors: D.Tokens.colors

    visible: opacity > 0
    opacity: shown ? 1 : 0
    scale: shown ? 1 : ControlMetrics.controlEditPanelScale
    Behavior on opacity {
        NumberAnimation {
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }

    // Opened, it starts over: All Controls, nothing searched for, the field ready to type in.
    onShownChanged: {
        if (shown) {
            gallery.category = "";
            field.text = "";
            controls.contentY = 0;
            Qt.callLater(() => field.forceActiveFocus());
        }
    }

    // How each category is pictured in the sidebar: a sign on a coloured tile, the colours
    // the design's own, picked as the design's sidebar has them: Battery green,
    // Connectivity and Display blue, Desktop & Files and Lock Screen black, Fast User
    // Switching and Keyboards grey, Focus indigo, Now Playing pink.
    readonly property var categoryLooks: ({
        "Accessibility Shortcuts": { symbol: "accessibility", tint: colors.accentsBlue },
        "Battery": { symbol: "battery", tint: colors.accentsGreen },
        "Connectivity": { symbol: "wifi", tint: colors.accentsBlue },
        "Desktop & Files": { symbol: "desktop", tint: colors.graysBlack },
        "Display & Brightness": { symbol: "display", tint: colors.accentsBlue },
        "Fast User Switching": { symbol: "person", tint: colors.graysGray },
        "Focus": { symbol: "focus", tint: colors.accentsIndigo },
        "Keyboard Brightness": { symbol: "keyboard", tint: colors.graysGray },
        "Keyboards": { symbol: "keyboard", tint: colors.graysGray },
        "Lock Screen": { symbol: "lock", tint: colors.graysBlack },
        "Now Playing": { symbol: "play", tint: colors.accentsPink },
        "Screenshot": { symbol: "screenshot", tint: colors.graysGray },
        "Sleep & Shut Down": { symbol: "power", tint: colors.accentsIndigo },
        "Sound": { symbol: "volume-high", tint: colors.accentsRed }
    })

    // The controls this machine can have, in the catalog's order.
    readonly property var offered: center ? center.allControls.filter(id => center.available(id)) : []
    // The categories with any control in them, by name.
    readonly property var categories: {
        const names = [];
        for (const id of offered) {
            const name = center.catalog[id].category;
            if (names.indexOf(name) < 0) {
                names.push(name);
            }
        }
        return names.sort();
    }
    // What the controls' side shows: sections of a name and its controls. All Controls
    // has Suggestions first (what is not in Control Center yet), then every category; a
    // category only itself; a search what it finds, by category.
    readonly property var sections: {
        if (!center) {
            return [];
        }
        const out = [];
        const searching = gallery.query.length > 0;
        if (!searching && gallery.category === "") {
            // The larger first, so that they lie together as WaveOS's suggestions do.
            const left = offered.filter(id => center.working.indexOf(id) < 0);
            const area = id => center.sizeOf(id).w * center.sizeOf(id).h;
            left.sort((a, b) => area(b) - area(a) || offered.indexOf(a) - offered.indexOf(b));
            if (left.length > 0) {
                out.push({ title: "Suggestions", ids: left });
            }
        }
        for (const name of categories) {
            if (!searching && gallery.category !== "" && gallery.category !== name) {
                continue;
            }
            const ids = offered.filter(id => center.catalog[id].category === name
                && (!searching || center.controlName(id).toLowerCase().indexOf(gallery.query) >= 0
                    || name.toLowerCase().indexOf(gallery.query) >= 0));
            if (ids.length > 0) {
                out.push({ title: name, ids: ids });
            }
        }
        return out;
    }

    FontMetrics {
        id: nameMetrics
        font: ControlMetrics.controlEditNameFont
    }

    // Lays a section's controls on a grid of six of Control Center's columns, each in the
    // highest place its columns leave, the leftmost of equals: where each goes, its tile's
    // size and how many lines its name takes; and how tall it all is.
    function arrange(ids) {
        const step = ControlMetrics.controlUnit + ControlMetrics.controlGap;
        const sky = [];
        for (let c = 0; c < ControlMetrics.controlEditColumns; ++c) {
            sky.push(0);
        }
        const items = [];
        for (const id of ids) {
            const size = center.sizeOf(id);
            const tileWidth = size.w * step - ControlMetrics.controlGap;
            const tileHeight = size.h * step - ControlMetrics.controlGap;
            const nameWidth = Math.min(tileWidth, ControlMetrics.controlEditNameWidth);
            const lines = nameMetrics.advanceWidth(center.controlName(id)) > nameWidth ? 2 : 1;
            let column = 0;
            let top = Infinity;
            for (let c = 0; c + size.w <= ControlMetrics.controlEditColumns; ++c) {
                const y = Math.max(...sky.slice(c, c + size.w));
                if (y < top) {
                    top = y;
                    column = c;
                }
            }
            items.push({ id: id, x: column * step, y: top, tileWidth: tileWidth, tileHeight: tileHeight,
                         nameWidth: nameWidth, lines: lines });
            const bottom = top + tileHeight + ControlMetrics.controlEditNameTop + lines * ControlMetrics.controlEditNameLine;
            for (let c = column; c < column + size.w; ++c) {
                sky[c] = bottom + ControlMetrics.controlEditItemGap;
            }
        }
        return { items: items, height: Math.max(0, Math.max(...sky) - ControlMetrics.controlEditItemGap) };
    }

    Glass {
        anchors.fill: parent
        radius: ControlMetrics.controlEditPanelRadius
    }

    // A press on the panel stays on it, and does not close Control Center.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: field.forceActiveFocus()
        onWheel: wheel => wheel.accepted = true
    }

    // The sidebar.
    Item {
        id: sidebar
        width: ControlMetrics.controlEditSidebar
        height: parent.height

        // The search field, ringed while it is being typed in.
        Item {
            x: ControlMetrics.controlEditSearchX
            y: ControlMetrics.controlEditSearchY
            width: ControlMetrics.controlEditSearchWidth
            height: ControlMetrics.controlEditSearchHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: -ControlMetrics.controlEditSearchRing
                radius: height / 2
                color: "transparent"
                border.width: ControlMetrics.controlEditSearchRing
                border.color: Qt.rgba(gallery.colors.controlsTint.r, gallery.colors.controlsTint.g, gallery.colors.controlsTint.b, 0.5)
                visible: field.activeFocus
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: ControlMetrics.controlEditSearchFill
            }
            D.SymbolIcon {
                x: ControlMetrics.controlEditSearchGlassX - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: ControlMetrics.controlEditSearchGlass
                color: gallery.colors.labelsSecondary
                source: "qrc:/symbols/magnifier.svg"
            }
            Text {
                x: ControlMetrics.controlEditSearchTextX
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text.length === 0
                text: "Search Controls"
                color: gallery.colors.labelsSecondary
                font: ControlMetrics.controlEditSearchFont
            }
            TextInput {
                id: field
                x: ControlMetrics.controlEditSearchTextX
                width: parent.width - x - parent.height / 2
                anchors.verticalCenter: parent.verticalCenter
                color: gallery.colors.labelsPrimary
                selectionColor: Qt.rgba(gallery.colors.controlsTint.r, gallery.colors.controlsTint.g, gallery.colors.controlsTint.b, 0.3)
                font: ControlMetrics.controlEditSearchFont
                clip: true
                cursorDelegate: Rectangle {
                    width: 2
                    color: gallery.colors.controlsTint
                    visible: field.cursorVisible
                }
                Keys.onEscapePressed: gallery.center.finishEditing()
                onTextChanged: controls.contentY = 0
            }
        }

        ListView {
            id: list
            y: ControlMetrics.controlEditRowTop
            width: parent.width
            height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [""].concat(gallery.categories)

            delegate: Item {
                id: row
                required property string modelData
                readonly property bool chosen: gallery.category === modelData && gallery.query.length === 0
                readonly property var look: gallery.categoryLooks[modelData]
                width: ListView.view.width
                height: ControlMetrics.controlEditRowHeight

                D.SquircleRect {
                    x: ControlMetrics.controlEditRowInset
                    width: parent.width - 2 * ControlMetrics.controlEditRowInset
                    height: parent.height
                    radius: ControlMetrics.controlEditRowRadius
                    color: ControlMetrics.controlEditRowChosen
                    visible: row.chosen
                }
                // All Controls has its sign alone, the categories theirs on a coloured tile.
                D.SquircleRect {
                    id: icon
                    x: ControlMetrics.controlEditRowIconX
                    anchors.verticalCenter: parent.verticalCenter
                    width: ControlMetrics.controlEditRowIcon
                    height: ControlMetrics.controlEditRowIcon
                    radius: ControlMetrics.controlEditRowIconRadius
                    color: row.look ? row.look.tint : "transparent"

                    D.SymbolIcon {
                        anchors.centerIn: parent
                        size: ControlMetrics.controlEditRowIconSign
                        color: row.look ? gallery.colors.graysWhite : gallery.colors.labelsPrimary
                        source: "qrc:/symbols/" + (row.look ? row.look.symbol : "controls") + ".svg"
                    }
                }
                Text {
                    x: ControlMetrics.controlEditRowTextX
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - ControlMetrics.controlEditRowInset
                    elide: Text.ElideRight
                    text: row.modelData === "" ? "All Controls" : row.modelData
                    color: gallery.colors.labelsPrimary
                    font: ControlMetrics.controlEditRowFont
                }
                D.ActionArea {
                    label: row.modelData || qsTr("All Controls")
                    onClicked: {
                        field.text = "";
                        gallery.category = row.modelData;
                        controls.contentY = 0;
                    }
                }
            }
        }
    }

    // The line between the sidebar and the controls.
    Rectangle {
        x: ControlMetrics.controlEditSidebar
        width: 1
        height: parent.height
        color: ControlMetrics.controlEditDivider
    }

    // The controls' side.
    Flickable {
        id: controls
        x: ControlMetrics.controlEditSidebar + ControlMetrics.controlEditMainX
        width: parent.width - x - ControlMetrics.controlEditMainEnd
        height: parent.height - ControlMetrics.controlEditFoot
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: column.height + ControlMetrics.controlEditSectionAfter

        Column {
            id: column
            width: parent.width
            topPadding: ControlMetrics.controlEditCardY

            GalleryIntro {
                visible: gallery.category === "" && gallery.query.length === 0
                heading: "What’s New"
                description: "Control Center is yours to arrange — add the controls you use, take away the ones you don’t, and drag them into the order you like."
            }

            // The sections.
            Repeater {
                model: gallery.sections

                Item {
                    id: section
                    required property var modelData
                    required property int index
                    // Under the card or an earlier section, a line first.
                    readonly property bool ruled: index > 0
                    readonly property var arranged: gallery.arrange(modelData.ids)

                    width: column.width
                    height: (ruled ? ControlMetrics.controlEditSectionAfter + 1 : 0) + ControlMetrics.controlEditSectionTop
                        + ControlMetrics.controlEditSectionGap + arranged.height

                    Rectangle {
                        y: ControlMetrics.controlEditSectionAfter
                        width: parent.width
                        height: 1
                        color: ControlMetrics.controlEditSeparator
                        visible: section.ruled
                    }
                    Text {
                        id: header
                        y: (section.ruled ? ControlMetrics.controlEditSectionAfter + 1 : 0) + ControlMetrics.controlEditSectionTop
                        text: section.modelData.title
                        color: gallery.colors.labelsSecondary
                        font: ControlMetrics.controlEditSectionFont
                    }

                    Repeater {
                        model: section.arranged.items

                        Item {
                            id: entry
                            required property var modelData
                            readonly property string control: modelData.id
                            readonly property bool placed: gallery.center.working.indexOf(entry.control) >= 0

                            x: ControlMetrics.controlEditGridInset + modelData.x
                            y: header.y + ControlMetrics.controlEditSectionGap + modelData.y
                            width: modelData.tileWidth
                            height: modelData.tileHeight + ControlMetrics.controlEditNameTop + modelData.lines * ControlMetrics.controlEditNameLine
                            opacity: placed ? ControlMetrics.controlEditPlacedOpacity : 1

                            Loader {
                                id: preview
                                readonly property string kind: entry.control
                                // Read by the control inside: it lies on this panel's glass.
                                readonly property bool preview: true
                                width: entry.modelData.tileWidth
                                height: entry.modelData.tileHeight
                                sourceComponent: gallery.center.catalog[entry.control].component
                            }
                            Text {
                                x: (entry.width - width) / 2
                                y: entry.modelData.tileHeight + ControlMetrics.controlEditNameTop
                                width: entry.modelData.nameWidth
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                lineHeightMode: Text.FixedHeight
                                lineHeight: ControlMetrics.controlEditNameLine
                                text: gallery.center.controlName(entry.control)
                                color: gallery.colors.labelsPrimary
                                font: ControlMetrics.controlEditNameFont
                            }

                            // Over the preview, so the control itself does nothing here: it is
                            // dragged into Control Center, or clicked to go at its end.
                            MouseArea {
                                property point start
                                property bool moving: false
                                width: entry.modelData.tileWidth
                                height: entry.modelData.tileHeight
                                enabled: !entry.placed
                                preventStealing: true
                                cursorShape: Qt.OpenHandCursor
                                onPressed: mouse => {
                                    start = Qt.point(mouse.x, mouse.y);
                                    moving = false;
                                }
                                onPositionChanged: mouse => {
                                    const point = mapToItem(null, mouse.x, mouse.y);
                                    if (!moving && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 4) {
                                        moving = true;
                                        gallery.center.beginDrag(entry.control, true, point, start);
                                    }
                                    if (moving) {
                                        gallery.center.moveDrag(point);
                                    }
                                }
                                onReleased: mouse => {
                                    if (moving) {
                                        gallery.center.endDrag(mapToItem(null, mouse.x, mouse.y));
                                    } else {
                                        gallery.center.addControl(entry.control);
                                    }
                                    moving = false;
                                }
                                onCanceled: {
                                    if (moving) {
                                        gallery.center.cancelDrag();
                                    }
                                    moving = false;
                                }
                            }
                        }
                    }
                }
            }

            // A search that finds nothing.
            Item {
                width: parent.width
                height: 120
                visible: gallery.sections.length === 0

                Text {
                    anchors.centerIn: parent
                    text: "No Results"
                    color: gallery.colors.labelsSecondary
                    font: ControlMetrics.controlEditCardTitle
                }
            }
        }
    }

    // The foot: a line, what to do, and Done.
    Rectangle {
        x: controls.x
        y: parent.height - ControlMetrics.controlEditFoot
        width: controls.width
        height: 1
        color: ControlMetrics.controlEditSeparator
    }
    Text {
        x: controls.x + ControlMetrics.controlEditFootTextX
        anchors.verticalCenter: done.verticalCenter
        width: done.x - x - ControlMetrics.controlEditDoneInset
        elide: Text.ElideRight
        text: "Drag a control to place it in Control Center, or click it."
        color: gallery.colors.labelsPrimary
        font: ControlMetrics.controlEditFootFont
    }
    Item {
        id: done
        x: parent.width - width - ControlMetrics.controlEditDoneInset
        y: parent.height - height - ControlMetrics.controlEditDoneInset
        width: ControlMetrics.controlEditDoneWidth
        height: ControlMetrics.controlEditDoneHeight
        scale: donePress.pressed ? 0.96 : 1
        Behavior on scale {
            NumberAnimation {
                duration: donePress.pressed ? D.Motion.instant : D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: gallery.colors.controlsTint
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "black"
            opacity: donePress.pressed ? 0.15 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: D.Motion.instant
                    easing.type: D.Motion.outCubic
                }
            }
        }
        Text {
            anchors.centerIn: parent
            text: "Done"
            color: gallery.colors.graysWhite
            font: ControlMetrics.controlEditDoneFont
        }
        D.ActionArea {
            label: qsTr("Done")
            id: donePress
            onClicked: gallery.center.finishEditing()
        }
    }
}

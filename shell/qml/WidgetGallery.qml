pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// The gallery that offers widgets while they are being edited, as the design's: a panel at
// the bottom of the screen with a search field and the apps there are widgets from down
// its side (All Widgets first), and beside them each kind of widget in every size it comes
// in, drawn live, with the size's name under each. A click on one adds it; Done, at the
// foot, ends the editing. The desktop's widgets and Notification Center's both use it;
// each keeps its own widgets. Made as Control Center's gallery is (Look.gallery*, with
// Control Center's measured search field and rows).
//
// Put it straight in a window that covers the screen: it places itself, centred along the
// bottom, and comes up from under the screen's edge while `shown`.
Item {
    id: gallery

    property bool shown: false
    // Now, for the pictures' clocks.
    property date now: new Date()
    // Where a widget clicked goes, for the words at the foot.
    property string destination: "the desktop"
    // The app chosen in the sidebar; "" for All Widgets.
    property string source: ""
    readonly property string query: field.text.trim().toLowerCase()
    readonly property D.Palette colors: D.Tokens.colors

    // A widget of this kind and size is wanted.
    signal picked(string kind, string size)
    // Done was pressed.
    signal done()
    // A widget is being dragged out: its kind and size, where the pointer is in the window,
    // and where in the widget it is held; then where the pointer goes, and where it is let
    // go ((-1, -1) when the drag was taken away).
    signal dragBegan(string kind, string size, point point, point grab)
    signal dragMoved(point point)
    signal dragEnded(point point)

    // Whether a point of the window is on the gallery, where a widget let go is not added.
    function covers(point) {
        return point.x >= x && point.x < x + width && point.y >= y && point.y < y + height;
    }

    function kindOf(kind) {
        return Catalog.kindOf(kind);
    }

    // How each app is pictured in the sidebar, as Control Center's categories are: a sign
    // on a tile of the app's colour.
    readonly property var sourceLooks: ({
        "Batteries": { symbol: "battery", tint: colors.accentsGreen },
        "Calendar": { symbol: "calendar", tint: colors.accentsRed },
        "Clock": { symbol: "clock", tint: colors.graysBlack },
        "Photos": { symbol: "photo", tint: colors.accentsOrange },
        "Weather": { symbol: "weather", tint: colors.accentsBlue }
    })
    // The kinds shown: an app's, all of them, or what a search finds.
    readonly property var shownKinds: Catalog.kinds.filter(k => query.length > 0
        ? (k.name + " " + k.about + " " + k.source).toLowerCase().indexOf(query) >= 0
        : source === "" || k.source === source)

    x: parent ? (parent.width - width) / 2 : 0
    y: !parent ? 0 : gallery.shown ? parent.height - height - Look.galleryBottom : parent.height + Look.widgetShadowRoom
    width: Look.galleryWidth
    height: Look.galleryHeight
    visible: parent && y < parent.height
    Behavior on y {
        NumberAnimation {
            duration: D.Motion.spatial
            easing.type: D.Motion.outCubic
        }
    }

    // Opened, it starts over: All Widgets, nothing searched for, the field ready to type in.
    onShownChanged: {
        if (shown) {
            gallery.source = "";
            field.text = "";
            kinds.contentY = 0;
            Qt.callLater(() => field.forceActiveFocus());
        }
    }

    WidgetPlate {
        anchors.fill: parent
        radius: Look.galleryRadius
        fill: Look.galleryFill
        hairline: Look.widgetButtonHairline
        maskInput: false
    }
    // A press on the gallery stays on it, and is not one on what is behind it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: field.forceActiveFocus()
        onWheel: wheel => wheel.accepted = true
    }

    // The sidebar.
    Item {
        width: Look.gallerySidebar
        height: parent.height

        // The search field, ringed while it is being typed in.
        Item {
            x: Look.controlEditSearchX
            y: Look.controlEditSearchY
            width: Look.gallerySidebar - 2 * Look.controlEditSearchX
            height: Look.controlEditSearchHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: -Look.controlEditSearchRing
                radius: height / 2
                color: "transparent"
                border.width: Look.controlEditSearchRing
                border.color: Qt.rgba(gallery.colors.controlsTint.r, gallery.colors.controlsTint.g, gallery.colors.controlsTint.b, 0.5)
                visible: field.activeFocus
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Look.controlEditSearchFill
            }
            D.SymbolIcon {
                x: Look.controlEditSearchGlassX - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: Look.controlEditSearchGlass
                color: gallery.colors.labelsSecondary
                source: "qrc:/symbols/magnifier.svg"
            }
            Text {
                x: Look.controlEditSearchTextX
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text.length === 0
                text: "Search Widgets"
                color: gallery.colors.labelsSecondary
                font: Look.controlEditSearchFont
            }
            TextInput {
                id: field
                x: Look.controlEditSearchTextX
                width: parent.width - x - parent.height / 2
                anchors.verticalCenter: parent.verticalCenter
                color: gallery.colors.labelsPrimary
                selectionColor: Qt.rgba(gallery.colors.controlsTint.r, gallery.colors.controlsTint.g, gallery.colors.controlsTint.b, 0.3)
                font: Look.controlEditSearchFont
                clip: true
                cursorDelegate: Rectangle {
                    width: 2
                    color: gallery.colors.controlsTint
                    visible: field.cursorVisible
                }
                Keys.onEscapePressed: gallery.done()
                onTextChanged: kinds.contentY = 0
            }
        }

        ListView {
            y: Look.controlEditRowTop
            width: parent.width
            height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [""].concat(Catalog.sources())

            delegate: Item {
                id: row
                required property string modelData
                readonly property bool chosen: gallery.source === modelData && gallery.query.length === 0
                readonly property var look: gallery.sourceLooks[modelData]
                width: ListView.view.width
                height: Look.controlEditRowHeight

                D.SquircleRect {
                    x: Look.controlEditRowInset
                    width: parent.width - 2 * Look.controlEditRowInset
                    height: parent.height
                    radius: Look.controlEditRowRadius
                    color: Look.controlEditRowChosen
                    visible: row.chosen
                }
                // All Widgets has its sign alone, the apps theirs on a coloured tile.
                D.SquircleRect {
                    x: Look.controlEditRowIconX
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.controlEditRowIcon
                    height: Look.controlEditRowIcon
                    radius: Look.controlEditRowIconRadius
                    color: row.look ? row.look.tint : "transparent"

                    D.SymbolIcon {
                        anchors.centerIn: parent
                        size: Look.controlEditRowIconSign
                        color: row.look ? gallery.colors.graysWhite : gallery.colors.labelsPrimary
                        source: "qrc:/symbols/" + (row.look ? row.look.symbol : "apps") + ".svg"
                    }
                }
                Text {
                    x: Look.controlEditRowTextX
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - Look.controlEditRowInset
                    elide: Text.ElideRight
                    text: row.modelData === "" ? "All Widgets" : row.modelData
                    color: gallery.colors.labelsPrimary
                    font: Look.controlEditRowFont
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        field.text = "";
                        gallery.source = row.modelData;
                        kinds.contentY = 0;
                    }
                }
            }
        }
    }

    // The line between the sidebar and the widgets.
    Rectangle {
        x: Look.gallerySidebar
        width: 1
        height: parent.height
        color: Look.controlEditDivider
    }

    // The widgets' side: each kind, its name, what it shows, and a picture of it in each
    // size. Made only while the gallery is on the screen: a Weather picture asks for the
    // weather, and the rest draw clocks that move.
    Flickable {
        id: kinds
        x: Look.gallerySidebar + 1 + Look.controlEditMainX
        width: parent.width - x - Look.controlEditMainEnd
        height: parent.height - Look.controlEditFoot
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: list.height + Look.galleryKindTop

        Loader {
            id: list
            y: Look.galleryKindTop
            width: kinds.width
            active: gallery.visible
            sourceComponent: Column {
                width: kinds.width
                spacing: Look.galleryKindGap

                Repeater {
                    model: gallery.shownKinds

                    Item {
                        id: entry
                        required property var modelData
                        readonly property real tallest: Math.max(...modelData.sizes.map(s => Look.widgetHeight(s))) * Look.galleryPreviewScale

                        width: kinds.width
                        height: Look.galleryPreviewTop + tallest + Look.gallerySizeTop + 14

                        Text {
                            text: entry.modelData.name
                            color: gallery.colors.labelsPrimary
                            font: Look.widgetBodyFont
                        }
                        Text {
                            y: Look.galleryAboutTop
                            width: parent.width
                            elide: Text.ElideRight
                            text: entry.modelData.about
                            color: gallery.colors.labelsSecondary
                            font: Look.widgetSmallFont
                        }

                        Row {
                            y: Look.galleryPreviewTop
                            spacing: Look.galleryPreviewGap

                            Repeater {
                                model: entry.modelData.sizes

                                Item {
                                    id: offer
                                    required property string modelData
                                    readonly property real pictureHeight: Look.widgetHeight(modelData) * Look.galleryPreviewScale

                                    width: Look.widgetWidth(modelData) * Look.galleryPreviewScale
                                    height: pictureHeight + Look.gallerySizeTop + 14

                                    WidgetFace {
                                        kind: entry.modelData.kind
                                        size: offer.modelData
                                        now: gallery.now
                                        maskInput: false
                                        blurred: false
                                        shadow: false
                                        scale: Look.galleryPreviewScale * (pick.pressed ? 0.96 : 1)
                                        transformOrigin: Item.TopLeft
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: pick.pressed ? D.Motion.instant : D.Motion.control
                                                easing.type: D.Motion.outCubic
                                            }
                                        }
                                    }
                                    // A plus over the picture under the pointer.
                                    Rectangle {
                                        visible: pickHover.hovered
                                        x: -6
                                        y: -6
                                        width: Look.widgetBadge
                                        height: width
                                        radius: width / 2
                                        color: Look.galleryAdd
                                        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "#ffffff" }
                                        Rectangle { anchors.centerIn: parent; width: 2; height: 10; radius: 1; color: "#ffffff" }
                                    }
                                    Text {
                                        y: offer.pictureHeight + Look.gallerySizeTop
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: Catalog.sizeName(offer.modelData)
                                        color: gallery.colors.labelsSecondary
                                        font: Look.widgetSmallFont
                                    }
                                    HoverHandler {
                                        id: pickHover
                                        cursorShape: pick.moving ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    }
                                    // Clicked, it is added; dragged, it is taken out of the
                                    // gallery to where it is let go.
                                    MouseArea {
                                        id: pick
                                        property point start
                                        property bool moving: false
                                        width: parent.width
                                        height: offer.pictureHeight
                                        preventStealing: true
                                        onPressed: mouse => {
                                            start = Qt.point(mouse.x, mouse.y);
                                            moving = false;
                                        }
                                        onPositionChanged: mouse => {
                                            const point = mapToItem(null, mouse.x, mouse.y);
                                            if (!moving && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 4) {
                                                moving = true;
                                                // Where in the widget it is held, at its full size.
                                                gallery.dragBegan(entry.modelData.kind, offer.modelData, point,
                                                                  Qt.point(start.x / Look.galleryPreviewScale, start.y / Look.galleryPreviewScale));
                                            }
                                            if (moving) {
                                                gallery.dragMoved(point);
                                            }
                                        }
                                        onReleased: mouse => {
                                            if (moving) {
                                                gallery.dragEnded(mapToItem(null, mouse.x, mouse.y));
                                            } else {
                                                gallery.picked(entry.modelData.kind, offer.modelData);
                                            }
                                            moving = false;
                                        }
                                        onCanceled: {
                                            if (moving) {
                                                gallery.dragEnded(Qt.point(-1, -1));
                                            }
                                            moving = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // A search that finds nothing.
                Item {
                    width: kinds.width
                    height: 120
                    visible: gallery.shownKinds.length === 0

                    Text {
                        anchors.centerIn: parent
                        text: "No Results"
                        color: gallery.colors.labelsSecondary
                        font: Look.controlEditCardTitle
                    }
                }
            }
        }
    }

    // The foot: a line, what to do, and Done.
    Rectangle {
        x: kinds.x
        y: parent.height - Look.controlEditFoot
        width: kinds.width
        height: 1
        color: Look.controlEditSeparator
    }
    Text {
        x: kinds.x + Look.controlEditFootTextX
        anchors.verticalCenter: doneButton.verticalCenter
        width: doneButton.x - x - Look.controlEditDoneInset
        elide: Text.ElideRight
        text: "Drag a widget to " + gallery.destination + ", or click it."
        color: gallery.colors.labelsPrimary
        font: Look.controlEditFootFont
    }
    Item {
        id: doneButton
        x: parent.width - width - Look.controlEditDoneInset
        y: parent.height - height - Look.controlEditDoneInset
        width: Look.controlEditDoneWidth
        height: Look.controlEditDoneHeight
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
            font: Look.controlEditDoneFont
        }
        MouseArea {
            id: donePress
            anchors.fill: parent
            onClicked: gallery.done()
        }
    }
}

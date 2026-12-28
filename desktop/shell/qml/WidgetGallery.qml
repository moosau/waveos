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
// each keeps its own widgets. Both editors use the same search field and row metrics.
//
// Put it straight in a window that covers the screen: it places itself, centred along the
// bottom, and comes up from under the screen's edge while `shown`.
Item {
    id: picker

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
    y: !parent ? 0 : picker.shown ? parent.height - height - WidgetMetrics.galleryBottom : parent.height + WidgetMetrics.widgetShadowRoom
    readonly property real previewScale: Math.min(WidgetMetrics.galleryPreviewScale,
        Math.max(0.1, (kinds.width - 3 * WidgetMetrics.galleryPreviewGap)
            / (3 * WidgetMetrics.widgetWidth("small") + WidgetMetrics.widgetWidth("medium"))))
    width: Math.min(WidgetMetrics.galleryWidth, parent ? parent.width - 24 : WidgetMetrics.galleryWidth)
    height: Math.min(WidgetMetrics.galleryHeight, parent ? parent.height - WidgetMetrics.galleryBottom - 42 : WidgetMetrics.galleryHeight)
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
            picker.source = "";
            field.text = "";
            kinds.contentY = 0;
            Qt.callLater(() => field.forceActiveFocus());
        }
    }

    WidgetPlate {
        anchors.fill: parent
        radius: WidgetMetrics.galleryRadius
        fill: WidgetMetrics.galleryFill
        hairline: WidgetMetrics.widgetButtonHairline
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
        width: WidgetMetrics.gallerySidebar
        height: parent.height

        // The search field, ringed while it is being typed in.
        Item {
            x: ControlMetrics.controlEditSearchX
            y: ControlMetrics.controlEditSearchY
            width: WidgetMetrics.gallerySidebar - 2 * ControlMetrics.controlEditSearchX
            height: ControlMetrics.controlEditSearchHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: -ControlMetrics.controlEditSearchRing
                radius: height / 2
                color: "transparent"
                border.width: ControlMetrics.controlEditSearchRing
                border.color: Qt.rgba(picker.colors.controlsTint.r, picker.colors.controlsTint.g, picker.colors.controlsTint.b, 0.5)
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
                color: picker.colors.labelsSecondary
                source: "qrc:/symbols/magnifier.svg"
            }
            Text {
                x: ControlMetrics.controlEditSearchTextX
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text.length === 0
                text: "Search Widgets"
                color: picker.colors.labelsSecondary
                font: ControlMetrics.controlEditSearchFont
            }
            TextInput {
                id: field
                x: ControlMetrics.controlEditSearchTextX
                width: parent.width - x - parent.height / 2
                anchors.verticalCenter: parent.verticalCenter
                color: picker.colors.labelsPrimary
                selectionColor: Qt.rgba(picker.colors.controlsTint.r, picker.colors.controlsTint.g, picker.colors.controlsTint.b, 0.3)
                font: ControlMetrics.controlEditSearchFont
                clip: true
                cursorDelegate: Rectangle {
                    width: 2
                    color: picker.colors.controlsTint
                    visible: field.cursorVisible
                }
                Keys.onEscapePressed: picker.done()
                onTextChanged: kinds.contentY = 0
            }
        }

        ListView {
            y: ControlMetrics.controlEditRowTop
            width: parent.width
            height: parent.height - y
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [""].concat(Catalog.sources())

            delegate: Item {
                id: row
                required property string modelData
                readonly property bool chosen: picker.source === modelData && picker.query.length === 0
                readonly property var look: picker.sourceLooks[modelData]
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
                // All Widgets has its sign alone, the apps theirs on a coloured tile.
                D.SquircleRect {
                    x: ControlMetrics.controlEditRowIconX
                    anchors.verticalCenter: parent.verticalCenter
                    width: ControlMetrics.controlEditRowIcon
                    height: ControlMetrics.controlEditRowIcon
                    radius: ControlMetrics.controlEditRowIconRadius
                    color: row.look ? row.look.tint : "transparent"

                    D.SymbolIcon {
                        anchors.centerIn: parent
                        size: ControlMetrics.controlEditRowIconSign
                        color: row.look ? picker.colors.graysWhite : picker.colors.labelsPrimary
                        source: "qrc:/symbols/" + (row.look ? row.look.symbol : "apps") + ".svg"
                    }
                }
                Text {
                    x: ControlMetrics.controlEditRowTextX
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - ControlMetrics.controlEditRowInset
                    elide: Text.ElideRight
                    text: row.modelData === "" ? "All Widgets" : row.modelData
                    color: picker.colors.labelsPrimary
                    font: ControlMetrics.controlEditRowFont
                }
                D.ActionArea {
                    label: row.modelData || qsTr("All Widgets")
                    onClicked: {
                        field.text = "";
                        picker.source = row.modelData;
                        kinds.contentY = 0;
                    }
                }
            }
        }
    }

    // The line between the sidebar and the widgets.
    Rectangle {
        x: WidgetMetrics.gallerySidebar
        width: 1
        height: parent.height
        color: ControlMetrics.controlEditDivider
    }

    // The widgets' side: each kind, its name, what it shows, and a picture of it in each
    // size. Made only while the gallery is on the screen: a Weather picture asks for the
    // weather, and the rest draw clocks that move.
    Flickable {
        id: kinds
        x: WidgetMetrics.gallerySidebar + 1 + ControlMetrics.controlEditMainX
        width: parent.width - x - ControlMetrics.controlEditMainEnd
        height: parent.height - ControlMetrics.controlEditFoot
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: list.height + WidgetMetrics.galleryKindTop

        Loader {
            id: list
            y: WidgetMetrics.galleryKindTop
            width: kinds.width
            active: picker.visible
            sourceComponent: Column {
                width: kinds.width
                spacing: WidgetMetrics.galleryKindGap

                Column {
                    width: parent.width
                    spacing: WidgetMetrics.galleryKindTop
                    visible: picker.query.length === 0 && picker.source === ""

                    GalleryIntro {
                        visible: parent.width > 460
                        heading: "Widgets on " + picker.destination
                        description: "Drag widgets from this gallery to place them. To change a widget’s size or options, right-click it."
                        widgets: true
                    }
                    Text {
                        text: "Suggestions"
                        font: ControlMetrics.controlEditCardTitle
                        color: picker.colors.labelsPrimary
                    }
                    Row {
                        spacing: WidgetMetrics.galleryPreviewGap
                        Repeater {
                            model: ["clock", "calendar", "weather", "batteries"]
                            WidgetOffer {
                                required property string modelData
                                gallery: picker
                                kind: modelData
                                size: kind === "weather" ? "medium" : "small"
                                showLabel: false
                            }
                        }
                    }
                }
                Repeater {
                    model: picker.shownKinds

                    Item {
                        id: entry
                        required property var modelData
                        readonly property real tallest: Math.max(...modelData.sizes.map(s => WidgetMetrics.widgetHeight(s))) * picker.previewScale

                        width: kinds.width
                        height: WidgetMetrics.galleryPreviewTop + tallest + WidgetMetrics.gallerySizeTop + 14

                        Text {
                            text: entry.modelData.name
                            color: picker.colors.labelsPrimary
                            font: WidgetMetrics.widgetBodyFont
                        }
                        Text {
                            y: WidgetMetrics.galleryAboutTop
                            width: parent.width
                            elide: Text.ElideRight
                            text: entry.modelData.about
                            color: picker.colors.labelsSecondary
                            font: WidgetMetrics.widgetSmallFont
                        }

                        Row {
                            y: WidgetMetrics.galleryPreviewTop
                            spacing: WidgetMetrics.galleryPreviewGap

                            Repeater {
                                model: entry.modelData.sizes

                                WidgetOffer {
                                    required property string modelData
                                    gallery: picker
                                    kind: entry.modelData.kind
                                    size: modelData
                                }
                            }
                        }
                    }
                }

                // A search that finds nothing.
                Item {
                    width: kinds.width
                    height: 120
                    visible: picker.shownKinds.length === 0

                    Text {
                        anchors.centerIn: parent
                        text: "No Results"
                        color: picker.colors.labelsSecondary
                        font: ControlMetrics.controlEditCardTitle
                    }
                }
            }
        }
    }

    // The foot: a line, what to do, and Done.
    Rectangle {
        x: kinds.x
        y: parent.height - ControlMetrics.controlEditFoot
        width: kinds.width
        height: 1
        color: ControlMetrics.controlEditSeparator
    }
    Text {
        x: kinds.x + ControlMetrics.controlEditFootTextX
        anchors.verticalCenter: doneButton.verticalCenter
        width: doneButton.x - x - ControlMetrics.controlEditDoneInset
        elide: Text.ElideRight
        text: "Drag a widget to " + picker.destination + ", or click it."
        color: picker.colors.labelsPrimary
        font: ControlMetrics.controlEditFootFont
    }
    Item {
        id: doneButton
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
            color: picker.colors.controlsTint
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
            color: picker.colors.graysWhite
            font: ControlMetrics.controlEditDoneFont
        }
        D.ActionArea {
            label: qsTr("Done")
            id: donePress
            onClicked: picker.done()
        }
    }
}

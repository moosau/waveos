pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// A widget's own options, as the design's "Edit Widget" shows them: a panel of glass beside
// the widget, its name, and what it can be set to show. The Clock is set to a city's time
// zone, the World Clock's four faces each to one, from every city the time zone database
// names (WidgetData.zones), with the time there now beside each; Weather to where the
// computer is or to a city found by name (WeatherFeed.search). A choice is kept at once;
// Done, Escape or a click outside closes it.
//
// Put it straight in the widgets' window and `open` it at a widget's rectangle.
Item {
    id: editor

    property string kind: ""
    property var options: ({})
    property date now: new Date()
    readonly property bool shown: kind !== ""
    readonly property var info: Catalog.kindOf(kind)
    readonly property D.Palette colors: D.Tokens.colors

    // The World Clock's face being set, 0 to 3.
    property int slot: 0
    // Every city with a time zone, read once.
    property var allZones: []
    // Weather's search: what was found for what was typed.
    property var found: []
    property bool searching: false

    // A choice was made: the widget's options as they now are.
    signal chosen(var options)
    signal closed()

    // Opens for a widget of `kind` with `options`, beside `area` (the widget, in the window).
    function open(kind, options, area) {
        if (allZones.length === 0) {
            allZones = WidgetData.zones();
        }
        editor.options = options || {};
        editor.slot = 0;
        editor.found = [];
        field.text = "";
        editor.kind = kind;
        const room = WidgetMetrics.widgetEditorGap;
        x = area.x - width - room >= room ? area.x - width - room : Math.min(parent.width - width - room, area.x + area.width + room);
        y = Math.max(room, Math.min(parent.height - height - WidgetMetrics.galleryBottom, area.y));
        Qt.callLater(() => field.forceActiveFocus());
    }
    function close() {
        if (shown) {
            kind = "";
            closed();
        }
    }
    function choose(changes) {
        const next = Object.assign({}, editor.options || {}, changes);
        editor.options = next;
        chosen(next);
    }

    // The World Clock's four zones as they stand.
    readonly property var worldZones: options && options.zones && options.zones.length === 4
        ? options.zones : ["America/Los_Angeles", "Asia/Tokyo", "Australia/Sydney", "Europe/Paris"]
    // The zone the list has ticked.
    readonly property string currentZone: kind === "worldclock" ? worldZones[slot] : (options && options.zone ? options.zone : "")

    readonly property string query: field.text.trim().toLowerCase()
    readonly property var zoneRows: {
        const rows = [];
        if (kind === "clock" && query.length === 0) {
            rows.push({ zone: "", city: "This Computer", region: WidgetData.cityOf(WidgetData.localZone()) });
        }
        for (const zone of allZones) {
            if (query.length === 0 || zone.city.toLowerCase().indexOf(query) >= 0 || zone.region.toLowerCase().indexOf(query) >= 0) {
                rows.push(zone);
            }
        }
        return rows;
    }

    // The time in a zone, as the menu bar writes it.
    function timeIn(zone) {
        const there = zone === "" ? editor.now
            : new Date(editor.now.getTime() + (WidgetData.offset(zone) + editor.now.getTimezoneOffset() * 60) * 1000);
        return Look.clockTime(there) + (Look.clockHalves ? " " + Qt.formatTime(there, "AP") : "");
    }

    // Weather's search, a moment after the typing stops.
    Timer {
        id: searchWait
        interval: 350
        onTriggered: {
            const text = field.text.trim();
            if (text.length < 2) {
                editor.found = [];
                editor.searching = false;
                return;
            }
            WeatherFeed.search(text, results => {
                if (field.text.trim() === text) {
                    editor.found = results;
                    editor.searching = false;
                }
            });
        }
    }

    width: WidgetMetrics.widgetEditorWidth
    height: WidgetMetrics.widgetEditorHeight
    visible: opacity > 0
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.98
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

    WidgetPlate {
        anchors.fill: parent
        radius: WidgetMetrics.widgetEditorRadius
        fill: WidgetMetrics.galleryFill
        hairline: WidgetMetrics.widgetButtonHairline
        maskInput: false
    }
    // A press on the panel stays on it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: field.forceActiveFocus()
        onWheel: wheel => wheel.accepted = true
    }

    Column {
        id: head
        x: WidgetMetrics.widgetEditorPadding
        y: WidgetMetrics.widgetEditorPadding
        width: parent.width - 2 * WidgetMetrics.widgetEditorPadding
        spacing: 2

        Text {
            text: editor.info ? editor.info.name : ""
            color: editor.colors.labelsPrimary
            font: ControlMetrics.controlEditCardTitle
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: editor.kind === "weather" ? "Choose where this widget shows the weather."
                : editor.kind === "worldclock" ? "Choose a clock, then the city it shows."
                : "Choose the city whose time this clock shows."
            color: editor.colors.labelsSecondary
            font: WidgetMetrics.widgetSmallFont
        }
    }

    // The World Clock's four faces, to choose which is set.
    Row {
        id: slots
        visible: editor.kind === "worldclock"
        x: WidgetMetrics.widgetEditorPadding
        y: head.y + head.height + 12
        spacing: 6

        Repeater {
            model: editor.worldZones

            Item {
                id: chip
                required property string modelData
                required property int index
                readonly property bool chosen: editor.slot === index
                width: (WidgetMetrics.widgetEditorWidth - 2 * WidgetMetrics.widgetEditorPadding - 18) / 4
                height: 52

                D.SquircleRect {
                    anchors.fill: parent
                    radius: 10
                    color: chip.chosen ? editor.colors.controlsTint : ControlMetrics.controlEditCard
                }
                MiniClock {
                    x: (parent.width - width) / 2
                    y: 5
                    diameter: 26
                    readonly property date there: new Date(editor.now.getTime() + (WidgetData.offset(chip.modelData) + editor.now.getTimezoneOffset() * 60) * 1000)
                    hours: there.getHours()
                    minutes: there.getMinutes()
                    seconds: there.getSeconds()
                }
                Text {
                    y: 34
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    // Each zone goes by its city's name, as the widget gives it.
                    text: WidgetData.cityOf(chip.modelData)
                    color: chip.chosen ? "#ffffff" : editor.colors.labelsPrimary
                    font: WidgetMetrics.widgetSmallFont
                }
                D.ActionArea {
                    label: WidgetData.cityOf(chip.modelData)
                    onClicked: {
                        editor.slot = chip.index;
                        field.text = "";
                        list.positionViewAtBeginning();
                    }
                }
            }
        }
    }

    // The search field, ringed while it is typed in.
    Item {
        id: search
        x: WidgetMetrics.widgetEditorPadding
        y: (slots.visible ? slots.y + slots.height : head.y + head.height) + 12
        width: parent.width - 2 * WidgetMetrics.widgetEditorPadding
        height: ControlMetrics.controlEditSearchHeight

        Rectangle {
            anchors.fill: parent
            anchors.margins: -ControlMetrics.controlEditSearchRing
            radius: height / 2
            color: "transparent"
            border.width: ControlMetrics.controlEditSearchRing
            border.color: Qt.rgba(editor.colors.controlsTint.r, editor.colors.controlsTint.g, editor.colors.controlsTint.b, 0.5)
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
            color: editor.colors.labelsSecondary
            source: "qrc:/symbols/magnifier.svg"
        }
        Text {
            x: ControlMetrics.controlEditSearchTextX
            anchors.verticalCenter: parent.verticalCenter
            visible: field.text.length === 0
            text: "Search Cities"
            color: editor.colors.labelsSecondary
            font: ControlMetrics.controlEditSearchFont
        }
        TextInput {
            id: field
            x: ControlMetrics.controlEditSearchTextX
            width: parent.width - x - parent.height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: editor.colors.labelsPrimary
            selectionColor: Qt.rgba(editor.colors.controlsTint.r, editor.colors.controlsTint.g, editor.colors.controlsTint.b, 0.3)
            font: ControlMetrics.controlEditSearchFont
            clip: true
            Keys.onEscapePressed: editor.close()
            onTextChanged: {
                list.positionViewAtBeginning();
                if (editor.kind === "weather") {
                    editor.searching = text.trim().length >= 2;
                    searchWait.restart();
                }
            }
        }
    }

    // One choice in the list: a name, under it where it is, at the end the time there
    // (clocks) and a tick for the one chosen. Under the pointer, the accent behind it.
    component Choice: Item {
        id: choice
        property string title
        property string detail
        property string trailing
        property bool ticked: false
        property string symbol: ""
        signal picked()
        width: ListView.view ? ListView.view.width : parent.width
        height: WidgetMetrics.widgetEditorRow

        D.SquircleRect {
            anchors.fill: parent
            radius: 8
            color: D.Tokens.colors.controlsTint
            visible: hover.hovered
        }
        D.SymbolIcon {
            id: sign
            visible: choice.symbol !== ""
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            size: 14
            color: hover.hovered ? "#ffffff" : D.Tokens.colors.controlsTint
            source: choice.symbol !== "" ? "qrc:/symbols/" + choice.symbol + ".svg" : ""
        }
        Column {
            x: choice.symbol !== "" ? 32 : 10
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - (end.width + 36)
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: choice.title
                color: hover.hovered ? "#ffffff" : D.Tokens.colors.labelsPrimary
                font: ControlMetrics.controlEditRowFont
            }
            Text {
                width: parent.width
                visible: choice.detail !== ""
                elide: Text.ElideRight
                text: choice.detail
                color: hover.hovered ? Qt.rgba(1, 1, 1, 0.8) : D.Tokens.colors.labelsSecondary
                font: WidgetMetrics.widgetSmallFont
            }
        }
        Text {
            id: end
            anchors.right: tick.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: choice.trailing
            color: hover.hovered ? Qt.rgba(1, 1, 1, 0.85) : D.Tokens.colors.labelsSecondary
            font: WidgetMetrics.widgetSmallFont
        }
        D.Glyph {
            id: tick
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            name: "check"
            size: 12
            weight: Font.Bold
            color: hover.hovered ? "#ffffff" : D.Tokens.colors.controlsTint
            opacity: choice.ticked ? 1 : 0
        }
        HoverHandler {
            id: hover
        }
        TapHandler {
            onTapped: choice.picked()
        }
    }

    // The choices: cities with a time zone, or, for Weather, My Location and what was found.
    ListView {
        id: list
        x: WidgetMetrics.widgetEditorPadding - 4
        y: search.y + search.height + 10
        width: parent.width - 2 * WidgetMetrics.widgetEditorPadding + 8
        height: done.y - y - 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        visible: editor.kind !== "weather"
        model: editor.shown && editor.kind !== "weather" ? editor.zoneRows : []

        delegate: Choice {
            required property var modelData
            title: modelData.city
            detail: modelData.zone === "" ? "Local time, " + modelData.region : modelData.region
            trailing: editor.timeIn(modelData.zone)
            ticked: modelData.zone === editor.currentZone
            onPicked: {
                if (editor.kind === "worldclock") {
                    const zones = editor.worldZones.slice();
                    zones[editor.slot] = modelData.zone;
                    editor.choose({ zones: zones });
                } else {
                    editor.choose({ zone: modelData.zone });
                }
            }
        }
    }

    Flickable {
        id: places
        visible: editor.kind === "weather"
        x: WidgetMetrics.widgetEditorPadding - 4
        y: search.y + search.height + 10
        width: parent.width - 2 * WidgetMetrics.widgetEditorPadding + 8
        height: done.y - y - 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: placeList.height

    Column {
        id: placeList
        width: places.width

        Choice {
            width: parent.width
            symbol: "location"
            title: "My Location"
            detail: WeatherFeed.located ? (WeatherFeed.hereName || "Where this computer is") : "Not known on this computer"
            ticked: !(editor.options && editor.options.place)
            onPicked: editor.choose({ place: null })
        }
        Rectangle {
            width: parent.width
            height: 1
            color: ControlMetrics.controlEditSeparator
        }
        Text {
            width: parent.width
            height: 36
            verticalAlignment: Text.AlignVCenter
            leftPadding: 10
            visible: editor.searching || (editor.query.length >= 2 && editor.found.length === 0)
            text: editor.searching ? "Searching…" : "No Results"
            color: editor.colors.labelsSecondary
            font: ControlMetrics.controlEditRowFont
        }
        Text {
            width: parent.width
            height: 36
            verticalAlignment: Text.AlignVCenter
            leftPadding: 10
            visible: editor.query.length < 2 && !(editor.options && editor.options.place)
            text: "Type a city’s name to show its weather."
            color: editor.colors.labelsSecondary
            font: WidgetMetrics.widgetSmallFont
        }
        // The city chosen, while nothing is being searched for.
        Choice {
            width: parent.width
            visible: editor.query.length < 2 && !!(editor.options && editor.options.place)
            title: editor.options && editor.options.place ? editor.options.place.name : ""
            detail: editor.options && editor.options.place ? (editor.options.place.detail || "") : ""
            ticked: true
        }
        Repeater {
            model: editor.searching ? [] : editor.found

            Choice {
                required property var modelData
                width: parent.width
                title: modelData.name
                detail: modelData.detail
                ticked: !!(editor.options && editor.options.place) && editor.options.place.name === modelData.name
                        && Math.abs(editor.options.place.latitude - modelData.latitude) < 0.01
                onPicked: {
                    editor.choose({ place: { name: modelData.name, detail: modelData.detail,
                                             latitude: modelData.latitude, longitude: modelData.longitude } });
                    field.text = "";
                }
            }
        }
    }
    }

    // Done.
    Item {
        id: done
        x: parent.width - width - WidgetMetrics.widgetEditorPadding
        y: parent.height - height - WidgetMetrics.widgetEditorPadding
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
            color: editor.colors.controlsTint
        }
        Text {
            anchors.centerIn: parent
            text: "Done"
            color: editor.colors.graysWhite
            font: ControlMetrics.controlEditDoneFont
        }
        D.ActionArea {
            label: qsTr("Done")
            id: donePress
            onClicked: editor.close()
        }
    }
}

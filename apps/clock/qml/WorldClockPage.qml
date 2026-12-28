pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import WaveOS.Design
import WaveOSClock

// World Clock: the map above, with the night on it and the cities' dots, and the cities'
// cards in a row below, which scrolls sideways when there are more than fit. The cities
// are kept in the Clock's settings by their time zone (prefs.cities); + adds one
// (CityPicker), a card's menu removes it.
Item {
    id: page

    required property var prefs

    // Every second, the cards' clocks; the night moves with it.
    property int second: 0
    Timer {
        interval: 1000
        running: page.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: page.second++
    }

    readonly property var zones: {
        try {
            return JSON.parse(prefs.cities);
        } catch (e) {
            return [];
        }
    }
    // The minute now: the map's cities and their times change with it.
    property int minute: -1
    onSecondChanged: minute = new Date().getMinutes()
    readonly property var places: {
        page.minute;
        const list = [];
        for (const zone of zones) {
            const city = cities.city(zone);
            if (!city.zone)
                continue;
            const now = cities.now(zone);
            list.push(Object.assign({ now: now, time: now.time }, city));
        }
        return list;
    }
    property int selected: -1

    function add(zone) {
        const list = zones.slice();
        if (list.indexOf(zone) < 0)
            list.push(zone);
        prefs.cities = JSON.stringify(list);
        // The new card, in view.
        Qt.callLater(() => row.positionViewAtEnd());
    }
    function remove(zone) {
        prefs.cities = JSON.stringify(zones.filter(z => z !== zone));
        selected = -1;
    }

    focus: true
    Keys.onPressed: event => {
        if ((event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) && selected >= 0 && selected < zones.length) {
            remove(zones[selected]);
            event.accepted = true;
        }
    }

    WorldMap {
        id: map
        width: parent.width
        height: parent.height - Look.cardsHeight
        places: page.places
        tick: Math.floor(page.second / 30)
    }

    ListView {
        id: row
        y: map.height + Look.cardTop
        width: parent.width
        height: Look.cardHeight
        orientation: ListView.Horizontal
        spacing: Look.cardGap
        leftMargin: Look.cardInset
        rightMargin: Look.cardInset
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.zones
        QQC.ScrollBar.horizontal: ScrollBar {}

        delegate: CityCard {
            required property string modelData
            required property int index
            place: cities.city(modelData)
            now: { page.second; return cities.now(modelData); }
            selected: page.selected === index
            onClicked: {
                page.selected = index;
                page.forceActiveFocus();
            }
            onRemoveRequested: page.remove(modelData)
        }
    }

    Text {
        anchors.centerIn: row
        visible: page.zones.length === 0
        text: "No World Clocks"
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Tokens.title2Regular.pixelSize
        font.weight: Font.DemiBold
    }
}

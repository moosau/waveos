import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSetup

// Time Zone: a map of the world's time zones, the
// zone in use filled in the accent colour and the others with the same time now lightly,
// a pin on its city; clicked, the map chooses the zone there. Under the map, the zone's
// name and the field Closest City, which finds a city as it is typed and chooses its zone.
// A zone chosen is set at once, through timedated, as Settings > Date & Time sets it.
Step {
    id: step

    readonly property string zone: timeZones.zone

    icon: "globe-symbolic"
    title: "Select Your Time Zone"
    subtitle: "Click your area on the map, or find your closest city."

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Look.mapGap

        Item {
            width: Look.mapWidth
            height: Math.round(Look.mapWidth * map.aspect)

            ZoneMap {
                id: map
                anchors.fill: parent
                zone: step.zone
                // Solid, so that where two zones' shapes overlap neither shows darker.
                landColor: Qt.tint(Tokens.colors.windowBackground, Qt.alpha(Tokens.colors.labelsPrimary, Look.mapLand))
                bandColor: Qt.tint(Tokens.colors.windowBackground, Qt.alpha(Tokens.colors.accent, Look.mapBand))
                chosenColor: Tokens.colors.accent
                borderColor: Tokens.colors.windowBackground
            }
            // The pin on the city: the accent, ringed in white, with a soft shadow.
            Rectangle {
                id: pin
                readonly property point at: step.zone.length > 0 ? map.placeOf(step.zone) : Qt.point(-1, -1)
                visible: at.x >= 0 && map.width > 0
                x: Math.round(at.x - width / 2)
                y: Math.round(at.y - height / 2)
                width: Look.pinSize
                height: Look.pinSize
                radius: width / 2
                color: Tokens.colors.accentsRed
                border.color: "white"
                border.width: Look.pinRing

                Behavior on x {
                    NumberAnimation { duration: Look.stepSlide; easing.type: Easing.OutCubic }
                }
                Behavior on y {
                    NumberAnimation { duration: Look.stepSlide; easing.type: Easing.OutCubic }
                }
            }
            TapHandler {
                onTapped: point => {
                    const found = map.zoneAt(point.position.x, point.position.y);
                    if (found.length > 0) {
                        timeZones.choose(found);
                    }
                }
            }
        }

        // The zone's name and its offset at the left; the field to find a city at the right.
        Item {
            width: Look.mapWidth
            height: Math.max(names.height, field.height)

            Column {
                id: names
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - files.width - Tokens.formLooks.rowSpacing

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: step.zone.length > 0 ? timeZones.nameOf(step.zone) : ""
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.headlineRegular
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: timeZones.trouble.length > 0 ? timeZones.trouble
                        : step.zone.length > 0 ? timeZones.cityOf(step.zone) + " · " + timeZones.offsetOf(step.zone) : ""
                    color: timeZones.trouble.length > 0 ? Tokens.colors.accentsRed : Tokens.colors.labelsSecondary
                    font: Tokens.subheadlineRegular
                }
            }
            Row {
                id: files
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.formLooks.trailingSpacing

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Closest City:"
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.bodyRegular
                }
                SearchField {
                    id: field
                    width: Look.cityFieldWidth
                    placeholderText: step.zone.length > 0 ? timeZones.cityOf(step.zone) : "City"
                    windowActive: true
                    // Return chooses the first city found; Return with nothing found goes on.
                    property var found: text.length > 0 ? timeZones.search(text, Look.cityListRows) : []
                    property int current: 0
                    onFoundChanged: current = 0
                    Keys.onDownPressed: current = Math.min(current + 1, found.length - 1)
                    Keys.onUpPressed: current = Math.max(current - 1, 0)
                    Keys.onReturnPressed: event => {
                        if (found.length > 0) {
                            step.pick(found[current].zone);
                        } else {
                            event.accepted = false;
                        }
                    }
                    Keys.onEscapePressed: {
                        clear();
                        focus = false;
                    }
                }
            }
        }
    }

    function pick(zone) {
        timeZones.choose(zone);
        field.clear();
        field.focus = false;
    }

    // The cities found, in a menu's shape and shadow, over the map just above the field:
    // under it the panel ends. It is drawn in the step, not as a menu of its own, and its
    // backing is solid, as the menu's glass needs a window of its own to blur behind it.
    Item {
        id: cities
        // Where the field is, read again each time it is typed in.
        readonly property point at: field.activeFocus ? field.mapToItem(parent, 0, 0) : Qt.point(0, 0)
        visible: field.activeFocus && field.found.length > 0
        z: 1
        x: at.x
        y: at.y - height - Look.cityListGap
        width: field.width
        height: list.height + 2 * Look.cityListPadding

        KitShadow {
            anchors.fill: parent
            radius: Look.cityListRadius
            shadows: [
                { "x": 0, "y": 5, "blur": 16, "spread": 0, "color": Tokens.dark ? "#4d000000" : "#40000000", "inner": false },
                { "x": 0, "y": 0, "blur": 1, "spread": 0, "color": Tokens.dark ? "#66000000" : "#1f000000", "inner": false }
            ]
        }
        Rectangle {
            anchors.fill: parent
            radius: Look.cityListRadius
            color: Tokens.dark ? Tokens.colors.fillsOpaqueQuaternary : Tokens.colors.windowBackground
            // The faint line right round a menu's edge.
            border.width: 1
            border.color: Qt.alpha(Tokens.colors.labelsPrimary, Tokens.dark ? 0.2 : 0.12)
        }
        Column {
            id: list
            x: Look.cityListPadding
            y: Look.cityListPadding
            width: parent.width - 2 * Look.cityListPadding

            Repeater {
                model: field.found

                T.ItemDelegate {
                    id: city
                    required property var modelData
                    required property int index
                    readonly property bool lit: hovered || index === field.current
                    width: list.width
                    height: 24
                    focusPolicy: Qt.NoFocus
                    onHoveredChanged: if (hovered) field.current = index
                    onClicked: step.pick(modelData.zone)

                    background: Rectangle {
                        radius: 6
                        color: city.lit ? Tokens.colors.accent : "transparent"
                    }
                    contentItem: Row {
                        leftPadding: 8
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: city.modelData.city
                            color: city.lit ? "white" : Tokens.colors.labelsPrimary
                            font: Tokens.bodyRegular
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: city.modelData.region
                            color: city.lit ? Qt.rgba(1, 1, 1, 0.75) : Tokens.colors.labelsSecondary
                            font: Tokens.bodyRegular
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import WaveOS.Design
import WaveOSClock
import "land.js" as Land

// World Clock's map: the whole world from west to east across the window, the night
// over the part of it where the sun has set (worked out from where the sun is overhead,
// Cities.subsolarPoint), with a pale line where it begins, a hairline at every 30
// degrees, and an orange dot for each city shown, with its name and time beside it.
Item {
    id: map

    // The cities shown: [{zone, city, latitude, longitude, time}].
    property var places: []
    // Changes every minute or so, to move the night along.
    property int tick: 0

    readonly property bool dark: Tokens.dark
    readonly property real span: Look.mapNorth - Look.mapSouth
    // The scale, degrees to points: the map covers the item, cut at the sides or the top
    // and bottom as the item's shape needs.
    readonly property real s: Math.max(width / 360, height / span)
    readonly property real originX: (width - 360 * s) / 2
    readonly property real originY: (height - span * s) / 2

    function px(longitude) {
        return originX + (longitude + 180) * s;
    }
    function py(latitude) {
        return originY + (Look.mapNorth - latitude) * s;
    }

    // Where night begins: for each longitude, the latitude the sun is on the horizon at.
    readonly property var sun: { map.tick; return cities.subsolarPoint(); }
    readonly property var terminator: {
        const points = [];
        let decl = sun.latitude;
        if (Math.abs(decl) < 0.1)
            decl = decl < 0 ? -0.1 : 0.1;
        const t = Math.tan(decl * Math.PI / 180);
        for (let lon = -180; lon <= 180; lon += 2) {
            const lat = Math.atan(-Math.cos((lon - sun.longitude) * Math.PI / 180) / t) * 180 / Math.PI;
            points.push(Qt.point(px(lon), py(lat)));
        }
        return points;
    }
    // The night itself: below the line when the north has the sun, above it otherwise.
    readonly property var night: {
        const points = terminator.slice();
        const edge = sun.latitude >= 0 ? py(-90) : py(90);
        points.push(Qt.point(px(180), edge));
        points.push(Qt.point(px(-180), edge));
        points.push(terminator[0]);
        return points;
    }

    clip: true

    Rectangle {
        anchors.fill: parent
        color: map.dark ? Look.oceanDark : Look.oceanLight
    }

    // The land, as one path on a plate of 360 by 180 degrees, scaled to the map.
    component LandShape: Shape {
        id: land
        property color fill
        x: map.originX
        y: map.originY - (90 - Look.mapNorth) * map.s
        width: 360
        height: 180
        scale: map.s
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: land.fill
            PathSvg { path: Land.path }
        }
    }

    // A hairline at every 30 degrees, bright by day and faint by night.
    component ZoneLines: Item {
        id: lines
        property real strength
        width: map.width
        height: map.height
        Repeater {
            model: 360 / Look.zoneLineStep - 1
            Rectangle {
                required property int index
                x: Math.round(map.px((index + 1) * Look.zoneLineStep - 180))
                width: 1
                height: lines.height
                color: map.dark ? "white" : "black"
                opacity: lines.strength
            }
        }
    }

    LandShape {
        fill: map.dark ? Look.landDayDark : Look.landDayLight
    }
    ZoneLines {
        strength: map.dark ? Look.zoneLineDayDark : Look.zoneLineLight
    }

    // The night: the land again, dark, seen only where the night is.
    Item {
        id: nightSide
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            color: map.dark ? Look.oceanDark : Qt.darker(Look.oceanLight, 1.12)
        }
        LandShape {
            fill: map.dark ? Look.landNightDark : Look.landNightLight
        }
        ZoneLines {
            strength: map.dark ? Look.zoneLineNightDark : Look.zoneLineLight
        }
    }
    Shape {
        id: nightShape
        anchors.fill: parent
        visible: false
        layer.enabled: true
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: "white"
            PathPolyline { path: map.night }
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: nightSide
        maskEnabled: true
        maskSource: nightShape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1.5
            strokeColor: map.dark ? Look.terminatorDark : Look.terminatorLight
            fillColor: "transparent"
            PathPolyline { path: map.terminator }
        }
    }

    Repeater {
        model: map.places

        Item {
            id: pin
            required property var modelData
            visible: modelData.latitude !== undefined && !modelData.unplaced
            x: map.px(modelData.longitude || 0)
            y: map.py(modelData.latitude || 0)

            Rectangle {
                x: -width / 2
                y: -height / 2
                width: Look.pinSize
                height: Look.pinSize
                radius: width / 2
                color: Look.pin
            }
            Column {
                x: Look.pinSize / 2 + Look.pinGap - 1
                y: -Look.pinSize
                Text {
                    text: pin.modelData.city
                    color: map.dark ? "white" : "black"
                    font.pixelSize: Look.pinNameSize
                    font.weight: Font.Bold
                    style: Text.Outline
                    styleColor: map.dark ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(1, 1, 1, 0.5)
                }
                Text {
                    text: pin.modelData.time || ""
                    color: map.dark ? "white" : "black"
                    font.pixelSize: Look.pinTimeSize
                    font.weight: Font.Medium
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The Weather widget, as the design's, on its sky (WidgetFace draws it, by day or by night):
// where, the temperature now, large, and at the foot what the weather is with today's high
// and low. The medium one has what the weather is at its top right and the next six hours
// along its foot. From Open-Meteo (WeatherFeed); while there is no answer it says why.
Item {
    id: weather

    property string size: "small"
    property bool dimmed: false
    readonly property bool medium: size === "medium"
    // The city chosen in its options ({name, latitude, longitude}), or null for where the
    // computer is.
    property var place: null
    readonly property var feed: WeatherFeed.revision >= 0 ? WeatherFeed.get(place) : ({})
    readonly property bool ready: feed.state === "ready"
    readonly property var now: feed.current || ({})

    readonly property color ink: dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
    readonly property color secondary: dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.8)

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    // The place watched, so that a change of place lets go of the one before.
    property var watched: null
    property bool watching: false
    function follow() {
        if (watching) {
            WeatherFeed.unwatch(watched);
        }
        watched = place;
        watching = true;
        WeatherFeed.watch(place);
    }
    onPlaceChanged: if (watching) follow()
    Component.onCompleted: follow()
    Component.onDestruction: if (watching) WeatherFeed.unwatch(watched)

    // A weather picture: the theme's in colour, or its shape in white on the pale glass.
    component Picture: Item {
        id: picture
        property string name
        property bool dimmed: false
        property real size: 20
        width: size
        height: size
        Image {
            anchors.fill: parent
            visible: !picture.dimmed
            source: picture.name ? "image://icon/" + picture.name : ""
            sourceSize: Qt.size(picture.size * 2, picture.size * 2)
        }
        D.SymbolIcon {
            anchors.fill: parent
            visible: picture.dimmed
            color: WidgetMetrics.widgetDimInk
            source: picture.name ? "image://icon/" + picture.name : ""
        }
    }

    // Where, and the temperature now.
    Column {
        x: 16
        y: 13
        visible: weather.ready

        Text {
            text: weather.feed.name || "My Location"
            color: weather.ink
            font: WidgetMetrics.widgetBodyFont
        }
        Text {
            text: (weather.now.temperature !== undefined ? weather.now.temperature : "") + "°"
            color: weather.ink
            font.pixelSize: 42
            font.weight: Font.Normal
        }
    }

    // What the weather is, and today's high and low: at the foot of the small one, at the
    // top right of the medium one.
    Column {
        visible: weather.ready
        x: weather.medium ? weather.width - width - 16 : 16
        y: weather.medium ? 16 : weather.height - height - 13
        spacing: 1

        Picture {
            anchors.right: weather.medium ? parent.right : undefined
            name: WeatherFeed.icon(weather.now.code, weather.now.day)
            dimmed: weather.dimmed
            size: 20
        }
        Text {
            anchors.right: weather.medium ? parent.right : undefined
            text: WeatherFeed.condition(weather.now.code, weather.now.day)
            color: weather.ink
            font: WidgetMetrics.widgetLabelFont
        }
        Text {
            anchors.right: weather.medium ? parent.right : undefined
            text: "H:" + weather.now.high + "° L:" + weather.now.low + "°"
            color: weather.ink
            font: WidgetMetrics.widgetLabelFont
        }
    }

    // The next six hours, along the medium one's foot.
    Row {
        visible: weather.ready && weather.medium
        x: 16
        y: weather.height - height - 12
        width: weather.width - 32

        Repeater {
            model: weather.feed.hours || []

            Column {
                id: hour
                required property var modelData
                width: (weather.width - 32) / 6
                spacing: 3

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: hour.modelData.label
                    color: weather.secondary
                    font: WidgetMetrics.widgetLabelFont
                }
                Picture {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: WeatherFeed.icon(hour.modelData.code, hour.modelData.day)
                    dimmed: weather.dimmed
                    size: 22
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: hour.modelData.temperature + "°"
                    color: weather.ink
                    font: WidgetMetrics.widgetBodyFont
                }
            }
        }
    }

    // No weather: why.
    Column {
        anchors.centerIn: parent
        width: parent.width - 32
        visible: !weather.ready
        spacing: 4

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: weather.feed.state === "noLocation" ? "Location Unavailable"
                : weather.feed.state === "failed" ? "Weather Unavailable" : "Weather"
            color: weather.ink
            font: WidgetMetrics.widgetBodyFont
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: weather.feed.state === "noLocation" ? "WaveOS doesn’t know where this computer is."
                : weather.feed.state === "failed" ? "The weather couldn’t be loaded. Check your internet connection."
                : "Loading…"
            color: weather.secondary
            font: WidgetMetrics.widgetSmallFont
        }
    }
}

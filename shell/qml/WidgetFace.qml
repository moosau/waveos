pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

// A widget of any kind, at any of its sizes, on what it lies on (WidgetCatalog.js): the
// darkened glass, a white card, the Weather's sky or the Photos' own picture. The desktop,
// Notification Center and the gallery all draw their widgets with it.
//
// `dimmed`, in front of an app's window, takes every widget to the design's pale look: the
// plate a grey glass that keeps little of the wallpaper's colour, and what it shows in
// white (Look.widgetDim*).
Item {
    id: face

    property string kind
    property string size: "small"
    property date now: new Date()
    property bool dimmed: false
    // What it is set to show (WidgetEditor): {zone} for the Clock, {zones} for the World
    // Clock, {place} for Weather.
    property var options: ({})
    // As WidgetPlate's: only the widget takes the pointer, and it blurs what is behind it.
    property bool maskInput: true
    property bool blurred: true
    property bool shadow: true

    readonly property var info: Catalog.kindOf(kind)
    readonly property string plateKind: info ? info.plate : "glass"
    readonly property var weather: plateKind === "weather" && WeatherFeed.revision >= 0 ? WeatherFeed.get(options ? options.place : null) : null
    readonly property bool night: weather !== null && weather.state === "ready" && !weather.current.day

    width: Look.widgetWidth(size)
    height: Look.widgetHeight(size)

    WidgetPlate {
        anchors.fill: parent
        // Photos' picture covers a card; with no picture it says so on the glass.
        card: !face.dimmed && (face.plateKind === "card" || (face.plateKind === "photo" && WidgetData.photos.length > 0))
        fill: face.dimmed ? Look.widgetDimFill : !face.blurred && !card ? Look.widgetPreviewFill : undefined
        saturation: face.dimmed ? Look.widgetDimSaturation : Look.widgetPlateSaturation
        maskInput: face.maskInput
        blurred: face.blurred
        shadow: face.shadow
    }
    // The Weather's sky, over its plate.
    D.SquircleRect {
        anchors.fill: parent
        visible: face.plateKind === "weather"
        radius: Look.widgetRadius
        color: face.night ? Look.widgetSkyNightTop : Look.widgetSkyDayTop
        bottomColor: face.night ? Look.widgetSkyNightBottom : Look.widgetSkyDayBottom
        opacity: face.dimmed ? 0 : 1
        Behavior on opacity {
            NumberAnimation {
                duration: D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
    }

    Loader {
        sourceComponent: ({
            clock: clockKind,
            worldclock: worldKind,
            digital: digitalKind,
            calendar: calendarKind,
            date: dateKind,
            batteries: batteriesKind,
            weather: weatherKind,
            photos: photosKind
        })[face.kind] || null
    }

    Component {
        id: clockKind
        ClockWidget { now: face.now; dimmed: face.dimmed; zone: face.options && face.options.zone ? face.options.zone : "" }
    }
    Component {
        id: worldKind
        WorldClockWidget { now: face.now; size: face.size; dimmed: face.dimmed; zones: face.options && face.options.zones ? face.options.zones : [] }
    }
    Component {
        id: digitalKind
        DigitalClockWidget { now: face.now; size: face.size; dimmed: face.dimmed }
    }
    Component {
        id: calendarKind
        CalendarWidget { now: face.now; size: face.size; dimmed: face.dimmed }
    }
    Component {
        id: dateKind
        DateWidget { now: face.now; dimmed: face.dimmed }
    }
    Component {
        id: batteriesKind
        BatteriesWidget { size: face.size; dimmed: face.dimmed }
    }
    Component {
        id: weatherKind
        WeatherWidget { size: face.size; dimmed: face.dimmed; place: face.options && face.options.place ? face.options.place : null }
    }
    Component {
        id: photosKind
        PhotosWidget { now: face.now; size: face.size; dimmed: face.dimmed }
    }
}

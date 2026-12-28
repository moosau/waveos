pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSWeather
import "forecast.js" as Forecast

// A place's weather, as WaveOS's Weather shows it beside the sidebar: at the top the
// place's name, the temperature large and thin, what the weather is and the day's high and
// low; under it the tiles, in as many columns as fit: the hours, the ten days, the air quality,
// and the small tiles. Scrolled, the header gives way to one line at the top. At the foot,
// when the forecast is and where it is from.
Item {
    id: view

    // {data, air, fetchedAt, failed} for the place, or null while there is nothing.
    property var entry: null
    property string name
    property bool here: false
    property bool fahrenheit: false
    property bool halves: true
    property bool loading: false
    // Room at the top for the window's own buttons (the + over a city being looked at).
    property real topInset: 0

    readonly property bool imperial: fahrenheit
    readonly property var forecast: entry ? entry.data : null
    readonly property bool ready: forecast !== null && forecast !== undefined && forecast.current !== undefined
    readonly property var now: ready ? Forecast.current(forecast) : ({})

    // ---- the tiles' layout ---------------------------------------------------------------
    readonly property real margin: Look.tilesMargin
    readonly property int columns: {
        const room = width - 2 * margin;
        if (room >= 3 * 290 + 2 * Look.tileGap)
            return 3;
        if (room >= 2 * Look.columnMinimum + Look.tileGap)
            return 2;
        return 1;
    }
    readonly property real columnWidth: Math.min(Look.columnWidth + 37, (width - 2 * margin - (columns - 1) * Look.tileGap) / columns)
    readonly property real contentWidth: columns * columnWidth + (columns - 1) * Look.tileGap
    readonly property real leftEdge: (width - contentWidth) / 2
    readonly property real square: (columnWidth - Look.tileGap) / 2
    readonly property real squareHeight: Math.max(150, square * 1.05)

    // Where each tile goes: the hours at the top of the first column with the ten days under
    // them, as WaveOS's, then the air quality, the wind, and pairs of small tiles, each into
    // the shortest column.
    readonly property var placed: {
        if (!ready)
            return [];
        const list = [];
        const top = Look.tilesTop - Look.headerHeight;
        const heights = [];
        for (let c = 0; c < columns; c++)
            heights.push(top);
        const dailyHeight = Look.tileTitleHeight + 1 + Math.min(10, Forecast.days(forecast).list.length) * Look.dayRowHeight + 4;
        const blocks = [{ kinds: ["hourly"], h: Look.hourlyHeight, first: true }, { kinds: ["daily"], h: dailyHeight, first: true }];
        if (entry.air && entry.air.current && entry.air.current.us_aqi !== null && entry.air.current.us_aqi !== undefined)
            blocks.push({ kinds: ["air"], h: Look.airHeight });
        blocks.push({ kinds: ["uv", "sun"], h: squareHeight });
        blocks.push({ kinds: ["wind"], h: 168 });
        blocks.push({ kinds: ["rain", "feels"], h: squareHeight });
        blocks.push({ kinds: ["humidity", "visibility"], h: squareHeight });
        blocks.push({ kinds: ["pressure", "moon"], h: squareHeight });
        for (const block of blocks) {
            let c = 0;
            for (let i = 1; i < columns && !block.first; i++) {
                if (heights[i] < heights[c] - 1)
                    c = i;
            }
            const x = leftEdge + c * (columnWidth + Look.tileGap);
            if (block.kinds.length === 1) {
                list.push({ kind: block.kinds[0], x: x, y: heights[c], w: columnWidth, h: block.h });
            } else {
                list.push({ kind: block.kinds[0], x: x, y: heights[c], w: square, h: block.h });
                list.push({ kind: block.kinds[1], x: x + square + Look.tileGap, y: heights[c], w: square, h: block.h });
            }
            heights[c] += block.h + Look.tileGap;
        }
        return list.concat([{ kind: "foot", x: leftEdge, y: Math.max.apply(null, heights), w: contentWidth, h: 60 }]);
    }
    readonly property real tilesHeight: placed.length > 0 ? placed[placed.length - 1].y + placed[placed.length - 1].h : 0

    function clockLabel(t) {
        return Forecast.clockLabel(t, view.halves);
    }
    // Page Up and Page Down, Home and End.
    function scrollBy(pages) {
        scroller.contentY = Math.max(0, Math.min(scroller.contentHeight - scroller.height, scroller.contentY + pages * (scroller.height - 80)));
    }
    function scrollTo(end) {
        scroller.contentY = end ? Math.max(0, scroller.contentHeight - scroller.height) : 0;
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        contentWidth: width
        contentHeight: Look.headerHeight + view.tilesHeight + 20
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        visible: view.ready
        T.ScrollBar.vertical: ScrollBar { dark: true }

        // WaveOS's scroll edge: scrolled, the tiles fade out under the one-line header.
        layer.enabled: contentY > 2
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: edgeMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        // ---- the header --------------------------------------------------------------
        Item {
            id: header
            width: parent.width
            height: Look.headerHeight
            opacity: Math.max(0, 1 - scroller.contentY / 140)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.nameCentre - 34
                spacing: 4
                // Over the town's name; where that is not known the name says it already.
                visible: view.here && view.name !== "My Location"
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 10
                    source: Look.icon("symbol-location")
                    color: "white"
                }
                Text {
                    text: "MY LOCATION"
                    color: "white"
                    font.pixelSize: WindowMetrics.caption
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.4
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.nameCentre - height / 2
                width: Math.min(implicitWidth, parent.width - 40)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: view.name
                color: "white"
                font.family: Tokens.displayFamily
                font.pixelSize: Look.nameSize
                font.weight: Font.Normal
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.08)
            }
            Text {
                id: bigTemperature
                // The degree sign hangs to the right of the number, which is centred.
                x: (parent.width - number.width) / 2
                y: Look.temperatureCentre - height / 2
                text: view.ready ? Forecast.degrees(view.now.temperature, view.fahrenheit) : ""
                color: "white"
                font.family: Tokens.displayFamily
                font.pixelSize: Look.temperatureSize
                font.weight: Font.ExtraLight
                TextMetrics {
                    id: number
                    font: bigTemperature.font
                    text: view.ready ? String(Forecast.temperature(view.now.temperature, view.fahrenheit)) : ""
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.conditionCentre - height / 2
                text: view.now.condition || ""
                color: "white"
                font.pixelSize: Look.conditionSize
                font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.highLowCentre - height / 2
                text: view.ready ? "H:" + Forecast.degrees(view.now.high, view.fahrenheit) + "  L:" + Forecast.degrees(view.now.low, view.fahrenheit) : ""
                color: "white"
                font.pixelSize: Look.conditionSize
                font.weight: Font.DemiBold
            }
            // Offline: the weather shown is the last that was fetched.
            Rectangle {
                visible: view.entry !== null && view.entry.failed === true
                anchors.horizontalCenter: parent.horizontalCenter
                y: 200
                height: 22
                width: offlineText.implicitWidth + 20
                radius: 11
                color: Qt.rgba(0, 0, 0, 0.22)
                Text {
                    id: offlineText
                    anchors.centerIn: parent
                    text: "Offline · " + Forecast.updatedText(view.entry ? view.entry.fetchedAt : 0, view.halves)
                    color: "white"
                    font.pixelSize: WindowMetrics.caption
                    font.weight: Font.DemiBold
                }
            }
        }

        // ---- the tiles -----------------------------------------------------------------
        Item {
            y: Look.headerHeight
            width: parent.width
            height: view.tilesHeight

            Repeater {
                model: view.placed
                Loader {
                    id: slot
                    required property var modelData
                    x: modelData.x
                    y: modelData.y
                    width: modelData.w
                    height: modelData.h
                    sourceComponent: {
                        switch (modelData.kind) {
                        case "hourly": return hourly;
                        case "daily": return daily;
                        case "air": return air;
                        case "uv": return uv;
                        case "sun": return sun;
                        case "wind": return wind;
                        case "rain": return rain;
                        case "feels": return feels;
                        case "humidity": return humidity;
                        case "visibility": return visibility;
                        case "pressure": return pressure;
                        case "moon": return moon;
                        case "foot": return foot;
                        }
                        return null;
                    }
                }
            }
        }
    }

    Item {
        id: edgeMask
        anchors.fill: scroller
        visible: false
        layer.enabled: true
        Rectangle {
            width: parent.width
            height: 84
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.62; color: "transparent" }
                GradientStop { position: 1; color: "white" }
            }
        }
        Rectangle {
            y: 84
            width: parent.width
            height: parent.height - y
            color: "white"
        }
    }

    // Scrolled: the place's name and the weather in one line at the top.
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.topInset + 10
        visible: view.ready
        opacity: Math.max(0, Math.min(1, (scroller.contentY - 110) / 50))
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: view.name
            color: "white"
            font.pixelSize: Tokens.title2Regular.pixelSize
            font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: view.ready ? Forecast.degrees(view.now.temperature, view.fahrenheit) + " | " + view.now.condition : ""
            color: Look.secondary
            font.pixelSize: WindowMetrics.body
            font.weight: Font.DemiBold
        }
    }

    // Nothing yet: the first forecast is on its way, or could not be had.
    Column {
        anchors.centerIn: parent
        visible: !view.ready
        spacing: 10
        width: Math.min(360, parent.width - 60)
        ProgressCircle {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: view.loading
            indeterminate: true
            dark: true
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: !view.loading
            text: "Weather Unavailable"
            color: "white"
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: !view.loading
            text: "The weather for " + (view.name || "this place") + " couldn’t be loaded. Check your internet connection."
            color: Look.secondary
            font.pixelSize: WindowMetrics.body
        }
    }

    // ---- the tiles' kinds ------------------------------------------------------------------
    Component {
        id: hourly
        HourlyTile {
            summary: Forecast.summary(view.forecast, view.imperial)
            hours: Forecast.hours(view.forecast, view.fahrenheit, view.halves)
        }
    }
    Component {
        id: daily
        DailyTile {
            days: Forecast.days(view.forecast)
            now: view.now.temperature || 0
            fahrenheit: view.fahrenheit
        }
    }
    Component {
        id: air
        AirQualityTile {
            air: view.entry.air
        }
    }
    Component {
        id: uv
        ValueTile {
            readonly property real index: view.forecast.hourly.uv_index[Forecast.hourIndex(view.forecast)] || 0
            title: "UV Index"
            symbol: "symbol-sun"
            value: Math.round(index)
            detail: Forecast.uvLevel(index)
            scaleColours: ["#34c759", "#ffd60a", "#ff9f0a", "#ff3b30", "#af52de"]
            position: index / 11
            note: Forecast.uvAdvice(view.forecast)
        }
    }
    Component {
        id: sun
        SunTile {
            readonly property int today: Forecast.todayIndex(view.forecast)
            sunrise: view.forecast.daily.sunrise[today]
            sunset: view.forecast.daily.sunset[today]
            nextSunrise: view.forecast.daily.sunrise[today + 1] || ""
            now: Forecast.stamp(Forecast.placeNow(view.forecast))
            clockLabel: view.clockLabel
        }
    }
    Component {
        id: wind
        WindTile {
            speed: view.forecast.current.wind_speed_10m
            gusts: view.forecast.current.wind_gusts_10m
            direction: view.forecast.current.wind_direction_10m
            imperial: view.imperial
        }
    }
    Component {
        id: rain
        ValueTile {
            readonly property real past: Forecast.rainPast(view.forecast)
            readonly property real next: Forecast.rainNext(view.forecast)
            title: "Precipitation"
            symbol: "symbol-drop"
            value: Forecast.rain(past, view.imperial)
            detail: "in last 24h"
            note: next >= 0.1 ? Forecast.rain(next, view.imperial) + " expected in next 24h." : "None expected in next 24h."
        }
    }
    Component {
        id: feels
        ValueTile {
            title: "Feels Like"
            symbol: "symbol-thermometer"
            value: Forecast.degrees(view.forecast.current.apparent_temperature, view.fahrenheit)
            note: Forecast.feelsLikeNote(view.forecast)
        }
    }
    Component {
        id: humidity
        ValueTile {
            title: "Humidity"
            symbol: "symbol-humidity"
            value: Math.round(view.forecast.current.relative_humidity_2m) + "%"
            note: Forecast.humidityNote(view.forecast, view.fahrenheit)
        }
    }
    Component {
        id: visibility
        ValueTile {
            readonly property real metres: view.forecast.hourly.visibility[Forecast.hourIndex(view.forecast)]
            title: "Visibility"
            symbol: "symbol-eye"
            value: Forecast.distance(metres, view.imperial)
            note: Forecast.visibilityNote(metres)
        }
    }
    Component {
        id: pressure
        ValueTile {
            title: "Pressure"
            symbol: "symbol-gauge"
            value: Forecast.pressure(view.forecast.current.pressure_msl, view.imperial)
            unit: Forecast.pressureUnit(view.imperial)
            detail: Forecast.pressureTrend(view.forecast) === "steady" ? "Steady" : Forecast.pressureTrend(view.forecast) === "rising" ? "Rising" : "Falling"
            note: "The pressure at sea level, " + Forecast.pressureTrend(view.forecast) + " over the last three hours."
        }
    }
    Component {
        id: moon
        MoonTile {}
    }
    Component {
        id: foot
        Item {
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                text: "Weather data from Open-Meteo.com"
                color: Look.secondary
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.Medium
                TapHandler { onTapped: Qt.openUrlExternally("https://open-meteo.com/") }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 24
                text: view.entry ? Forecast.updatedText(view.entry.fetchedAt, view.halves) : ""
                color: Look.secondary
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.Medium
            }
        }
    }
}

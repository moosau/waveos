pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import QtPositioning
import WaveOS.Design
import WaveOSWeather
import "forecast.js" as Forecast

// The Weather window, as WaveOS's: the sky of the place shown fills the window, the
// sidebar of places floats inside its left edge, and the place's weather is beside it
// (ForecastView). Where the computer is comes from GeoClue (QtPositioning's geoclue2
// plugin), while Settings' Location Services allows it; failing that, from where
// knighttimed last found it. Cities are found with Open-Meteo's search and kept in the
// settings; their forecasts come from Open-Meteo, are kept on disk (WeatherStore) and are
// shown from there, with the time they are from, when the network cannot be reached.
// The window draws its own frame, with the kit's corners and shadow.
Window {
    id: window

    // ---- settings -----------------------------------------------------------------------
    Settings {
        id: prefs
        // The cities kept: [{name, region, country, latitude, longitude}], as JSON.
        property string places: "[]"
        property string shownKey: "here"
        // "" follows the region's (°F in the United States), "c" or "f".
        property string units: ""
        property bool sidebarShown: true
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
        // Where the computer was last found, and the town's name, for showing My Location's
        // weather before GeoClue answers (or when it cannot).
        property real hereLatitude: 0
        property real hereLongitude: 0
        property bool hereKnown: false
        property string hereName: ""
    }

    readonly property bool fahrenheit: prefs.units === "f" || (prefs.units === "" && Qt.locale().measurementSystem === Locale.ImperialUSSystem)
    readonly property bool halves: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    readonly property bool sidebarShown: prefs.sidebarShown
    readonly property var saved: {
        try {
            return JSON.parse(prefs.places);
        } catch (e) {
            return [];
        }
    }

    // ---- where the computer is ----------------------------------------------------------
    readonly property bool locationAllowed: WeatherStore.locationAllowed
    property bool hereFromGeoClue: false
    property bool locating: true
    readonly property var here: locationAllowed && prefs.hereKnown
        ? { key: "here", here: true, name: prefs.hereName || "My Location", latitude: prefs.hereLatitude, longitude: prefs.hereLongitude }
        : null
    readonly property string hereProblem: !locationAllowed ? (WeatherStore.locationServicesOff ? "Location Services Off" : "Location Not Allowed")
                                       : here === null ? (locating ? "Locating…" : "Location Unavailable") : ""

    // Every place in the sidebar: My Location, then the cities in the order kept.
    readonly property var placeList: {
        const list = [{ key: "here", here: true, name: here ? here.name : "My Location", problem: hereProblem }];
        for (const p of saved)
            list.push({ key: Forecast.keyOf(p), name: p.name, region: p.region, country: p.country, latitude: p.latitude, longitude: p.longitude });
        return list;
    }

    // ---- the forecasts --------------------------------------------------------------------
    // Each place's: {data, air, fetchedAt, failed, loading}, by key. Replaced, never changed
    // in place, so that what shows one sees the change; `revision` goes up with each.
    property var entries: ({})
    property int revision: 0

    // A city found by the search and shown, not yet kept.
    property var preview: null
    readonly property bool previewing: preview !== null
    readonly property string shownKey: previewing ? preview.key : (placeList.some(p => p.key === prefs.shownKey) ? prefs.shownKey : "here")
    readonly property var shownPlace: previewing ? preview : placeList.find(p => p.key === shownKey) || placeList[0]
    readonly property var shownEntry: revision >= 0 ? entryFor(shownKey) : null
    readonly property var shownNow: shownEntry && shownEntry.data && shownEntry.data.current ? Forecast.current(shownEntry.data) : null

    function entryFor(key) {
        return entries[key] || null;
    }
    function setEntry(key, changes) {
        const next = Object.assign({}, entries);
        next[key] = Object.assign({}, entries[key] || {}, changes);
        entries = next;
        revision += 1;
    }
    function coordinatesOf(key) {
        if (key === "here")
            return here ? { latitude: here.latitude, longitude: here.longitude, name: here.name } : null;
        if (preview && preview.key === key)
            return preview;
        return placeList.find(p => p.key === key) || null;
    }

    function get(url, done) {
        const request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            let parsed = null;
            if (request.status === 200) {
                try {
                    parsed = JSON.parse(request.responseText);
                } catch (e) {
                    parsed = null;
                }
            }
            done(parsed);
        };
        request.open("GET", url);
        request.send();
    }

    // Fetches a place's forecast and its air quality, unless what is there is recent.
    function fetchPlace(key, force) {
        const where = coordinatesOf(key);
        if (!where)
            return;
        const entry = entryFor(key);
        if (!force && entry && entry.data && !entry.failed && Date.now() - entry.fetchedAt < 10 * 60 * 1000)
            return;
        if (entry && entry.loading)
            return;
        const latitude = Number(where.latitude).toFixed(4);
        const longitude = Number(where.longitude).toFixed(4);
        setEntry(key, { loading: true });
        get(Forecast.forecastUrl(latitude, longitude), data => {
            if (!data || !data.current || !data.hourly || !data.daily) {
                setEntry(key, { loading: false, failed: true });
                return;
            }
            setEntry(key, { data: data, fetchedAt: Date.now(), failed: false, loading: false });
            keep(key);
            get(Forecast.airUrl(latitude, longitude), air => {
                if (air && air.current) {
                    setEntry(key, { air: air });
                    keep(key);
                }
            });
        });
    }
    // The forecast, onto the disk: shown from there when offline, and read by the desktop's
    // Weather widgets. A city looked at but not kept is not.
    function keep(key) {
        if (previewing && preview.key === key && !saved.some(p => Forecast.keyOf(p) === key))
            return;
        const entry = entryFor(key);
        const where = coordinatesOf(key);
        if (!entry || !entry.data || !where)
            return;
        WeatherStore.writeCache(key, JSON.stringify({
            version: 1, fetchedAt: entry.fetchedAt, name: where.name || "",
            latitude: where.latitude, longitude: where.longitude, forecast: entry.data, air: entry.air || null
        }));
    }
    function loadKept(key) {
        const text = WeatherStore.readCache(key);
        if (text === "")
            return null;
        try {
            const kept = JSON.parse(text);
            if (kept.forecast && kept.forecast.current) {
                setEntry(key, { data: kept.forecast, air: kept.air, fetchedAt: kept.fetchedAt, failed: false, loading: false });
                return kept;
            }
        } catch (e) {
        }
        return null;
    }
    function refreshAll(force) {
        for (const p of placeList)
            fetchPlace(p.key, force);
        if (previewing)
            fetchPlace(preview.key, force);
    }

    // My Location moved (or was found): its weather again, and its town's name.
    function setHere(latitude, longitude) {
        locating = false;
        const moved = !prefs.hereKnown || Math.abs(latitude - prefs.hereLatitude) > 0.01 || Math.abs(longitude - prefs.hereLongitude) > 0.01;
        prefs.hereLatitude = latitude;
        prefs.hereLongitude = longitude;
        prefs.hereKnown = true;
        if (moved) {
            prefs.hereName = "";
            nameHere();
            fetchPlace("here", true);
        } else {
            if (prefs.hereName === "")
                nameHere();
            fetchPlace("here", false);
        }
    }
    function nameHere() {
        const request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE || request.status !== 200)
                return;
            try {
                const data = JSON.parse(request.responseText);
                const address = data.address || {};
                prefs.hereName = address.city || address.town || address.village || address.municipality || address.county || data.name || "";
            } catch (e) {
            }
        };
        request.open("GET", "https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&accept-language=en&lat="
                     + Number(prefs.hereLatitude).toFixed(2) + "&lon=" + Number(prefs.hereLongitude).toFixed(2));
        try {
            request.setRequestHeader("User-Agent", "WaveOS-Weather/1.0");
        } catch (e) {
        }
        request.send();
    }

    // Cities by name, from Open-Meteo's search: done([{name, region, country, latitude,
    // longitude, key}], failed).
    function searchCities(text, done) {
        get(Forecast.searchUrl(text), data => {
            if (data === null) {
                done([], true);
                return;
            }
            done((data.results || []).map(r => ({
                name: r.name,
                region: r.admin1 && r.admin1 !== r.name ? r.admin1 : "",
                country: r.country || "",
                latitude: r.latitude,
                longitude: r.longitude,
                key: Forecast.keyOf(r)
            })), false);
        });
    }

    // ---- what the sidebar and menus do ----------------------------------------------------
    function showPlace(key) {
        preview = null;
        prefs.shownKey = key;
        fetchPlace(key, false);
    }
    function showResult(result) {
        if (saved.some(p => Forecast.keyOf(p) === result.key)) {
            sidebar.clearSearch();
            showPlace(result.key);
            return;
        }
        preview = result;
        loadKept(result.key);
        fetchPlace(result.key, false);
    }
    function addPreview() {
        if (!preview)
            return;
        const list = saved.slice();
        list.push({ name: preview.name, region: preview.region, country: preview.country, latitude: preview.latitude, longitude: preview.longitude });
        prefs.places = JSON.stringify(list);
        const key = preview.key;
        preview = null;
        sidebar.clearSearch();
        prefs.shownKey = key;
        keep(key);
    }
    function removePlace(key) {
        if (key === "here")
            return;
        prefs.places = JSON.stringify(saved.filter(p => Forecast.keyOf(p) !== key));
        if (prefs.shownKey === key)
            prefs.shownKey = "here";
    }
    function movePlace(key, by) {
        const list = saved.slice();
        const at = list.findIndex(p => Forecast.keyOf(p) === key);
        const to = at + by;
        if (at < 0 || to < 0 || to >= list.length)
            return;
        const moved = list.splice(at, 1)[0];
        list.splice(to, 0, moved);
        prefs.places = JSON.stringify(list);
    }
    function toggleSidebar() {
        prefs.sidebarShown = !prefs.sidebarShown;
    }
    function setFahrenheit(on) {
        prefs.units = on ? "f" : "c";
    }
    function findCity() {
        if (!prefs.sidebarShown)
            prefs.sidebarShown = true;
        sidebar.focusSearch();
    }
    function toggleZoom() {
        if (visibility === Window.Maximized)
            showNormal();
        else
            showMaximized();
    }

    // ---- GeoClue ----------------------------------------------------------------------------
    PositionSource {
        id: geoclue
        name: "geoclue2"
        active: window.locationAllowed
        updateInterval: 15 * 60 * 1000
        preferredPositioningMethods: PositionSource.AllPositioningMethods
        PluginParameter { name: "desktopId"; value: "org.waveos.Weather" }
        onPositionChanged: {
            if (position.latitudeValid && position.longitudeValid) {
                window.hereFromGeoClue = true;
                window.setHere(position.coordinate.latitude, position.coordinate.longitude);
            }
        }
        onSourceErrorChanged: if (sourceError !== PositionSource.NoError) fallback.start()
    }
    // GeoClue gave nothing in time (or cannot be asked): where knighttimed last found it.
    Timer {
        id: fallback
        interval: 6000
        running: window.locationAllowed
        onTriggered: {
            const last = WeatherStore.lastKnownLocation;
            if (!window.hereFromGeoClue && last.latitude !== undefined)
                window.setHere(last.latitude, last.longitude);
            else if (!window.hereFromGeoClue)
                window.locating = false;
        }
    }
    Connections {
        target: WeatherStore
        function onLocationAllowedChanged() {
            if (WeatherStore.locationAllowed) {
                window.locating = true;
                fallback.restart();
            }
        }
    }

    // Each place again every ten minutes, while open; the one shown when the window comes
    // back into use, if it is older than that.
    Timer {
        interval: 10 * 60 * 1000
        running: true
        repeat: true
        onTriggered: window.refreshAll(false)
    }
    onActiveChanged: if (active) fetchPlace(shownKey, false)

    Component.onCompleted: {
        loadKept("here");
        for (const p of saved)
            loadKept(Forecast.keyOf(p));
        refreshAll(false);
    }

    // ---- the window -------------------------------------------------------------------------
    title: "Weather"
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    onClosing: {
        if (visibility !== Window.Maximized) {
            prefs.windowWidth = width;
            prefs.windowHeight = height;
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    // The colours of what lies over the sky follow it (Look.clearDay).
    Binding {
        target: Look
        property: "clearDay"
        value: window.shownNow ? Forecast.sky(window.shownNow.code) === "clear" && window.shownNow.day === true : true
    }

    AppMenuBar {
        host: window
    }

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
            anchors.fill: parent

            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            // The sky of the place shown, the whole window.
            Sky {
                anchors.fill: parent
                kind: window.shownNow ? Forecast.sky(window.shownNow.code) : "clear"
                night: window.shownNow ? !window.shownNow.day : false
                animated: window.visibility !== Window.Minimized && window.visibility !== Window.Hidden
            }

            ForecastView {
                id: forecastView
                x: window.sidebarShown ? Look.sidebarWidth : 0
                width: parent.width - x
                height: parent.height
                topInset: 0
                visible: !(window.shownKey === "here" && window.hereProblem !== "" && !(window.shownEntry && window.shownEntry.data))
                entry: window.shownEntry
                name: window.shownKey === "here" ? (window.here ? window.here.name : "My Location") : window.shownPlace ? window.shownPlace.name : ""
                here: window.shownKey === "here"
                fahrenheit: window.fahrenheit
                halves: window.halves
                loading: window.shownEntry ? window.shownEntry.loading === true : true
            }

            // My Location, when it cannot be had: why, and the way to Settings.
            Column {
                visible: !forecastView.visible
                x: forecastView.x + (forecastView.width - width) / 2
                y: (parent.height - height) / 2
                width: Math.min(380, forecastView.width - 60)
                spacing: 10
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: window.hereProblem === "Locating…" ? "Finding Your Location…" : window.hereProblem
                    color: "white"
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: !window.locationAllowed
                          ? "To see the weather where you are, turn on Location Services for Weather in Privacy & Security settings. You can still search for any city."
                          : window.locating ? "" : "WaveOS couldn’t find where this computer is. You can still search for any city."
                    color: Look.secondary
                    font.pixelSize: 13
                }
                PushButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !window.locationAllowed
                    dark: true
                    text: "Open Privacy & Security Settings…"
                    onClicked: WeatherStore.openLocationSettings()
                }
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown
                width: Look.sidebarWidth
                height: parent.height
                host: window
                onPlaceChosen: key => {
                    sidebar.clearSearch();
                    window.showPlace(key);
                }
                onResultChosen: result => window.showResult(result)
                onSearchCleared: window.preview = null
            }

            // Without the sidebar, the traffic lights and the sidebar button over the sky.
            WindowMover {
                visible: !window.sidebarShown
                width: parent.width
                height: 50
            }
            Row {
                visible: !window.sidebarShown
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
                spacing: 14
                WindowControls {
                    anchors.verticalCenter: parent.verticalCenter
                    dark: true
                }
                ToolbarButton {
                    anchors.verticalCenter: parent.verticalCenter
                    dark: true
                    controlSize: Design.Large
                    icon.source: Look.icon("symbol-sidebar")
                    onClicked: window.toggleSidebar()
                }
            }

            // Add the city looked at to the list.
            ToolbarButton {
                visible: window.previewing
                x: (window.sidebarShown ? Look.sidebarWidth : 150) + Look.addButtonGap
                y: Look.controlsCentre - height / 2
                width: Look.addButtonSize
                height: Look.addButtonSize
                dark: true
                controlSize: Design.Large
                icon.source: Look.icon("symbol-plus")
                onClicked: window.addPreview()
                ToolTip {
                    visible: parent.hovered
                    text: "Add to My Cities"
                }
            }
        }

        // The line just inside a dark window, as WaveOS draws it.
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }
    Shortcut { sequence: "PgDown"; onActivated: forecastView.scrollBy(1) }
    Shortcut { sequence: "PgUp"; onActivated: forecastView.scrollBy(-1) }
    Shortcut { sequence: "Ctrl+End"; onActivated: forecastView.scrollTo(true) }
    Shortcut { sequence: "Ctrl+Home"; onActivated: forecastView.scrollTo(false) }
}

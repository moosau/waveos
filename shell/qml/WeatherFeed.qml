pragma Singleton
import QtQuick
import WaveOSShell

// The weather for the Weather widgets, for each place one is set to: where the computer is
// (`null`, "My Location") or a city chosen in the widget's options ({name, latitude,
// longitude}). From Open-Meteo (open-meteo.com), which needs no account or key. Where the
// computer is comes from knighttimed, which found it for Night Shift (WidgetData.location),
// rounded to two places, about a kilometre; its town's name from OpenStreetMap's Nominatim,
// asked once for that rounded place at the level of a city. A city is found by name through
// Open-Meteo's own search. A place is asked about only while a widget shows it, then every
// half hour, or five minutes after a failure. Nothing is made up: until there is an answer,
// a place's `state` says why there is none. While Open-Meteo cannot be reached (offline,
// or before its first answer), a place is shown from the forecast the Weather app last
// fetched for it (WidgetData.weatherCache), at the hour it is now.
QtObject {
    id: feed

    // Goes up whenever anything here changes; what reads `get` reads it too.
    property int revision: 0
    // Every place watched, by key: {place, state, current, hours, fetchedAt, watchers}.
    // `state` is "noLocation", "loading", "ready" or "failed"; `current` is {temperature,
    // code, day, high, low}; `hours` the next six, [{label, temperature, code, day}].
    property var places: ({})
    // The name of the town where the computer is, once known.
    property string hereName: ""
    property string hereNameFor: ""

    readonly property bool fahrenheit: Qt.locale().measurementSystem === Locale.ImperialUSSystem
    readonly property bool located: WidgetData.location.latitude !== undefined

    function keyOf(place) {
        return place && place.latitude !== undefined ? Number(place.latitude).toFixed(2) + "," + Number(place.longitude).toFixed(2) : "here";
    }
    // Where a place is: a chosen city's own, or the computer's; null when not known.
    function coordinatesOf(place) {
        if (place && place.latitude !== undefined) {
            return { latitude: Number(place.latitude).toFixed(2), longitude: Number(place.longitude).toFixed(2) };
        }
        if (!located) {
            return null;
        }
        return { latitude: Number(WidgetData.location.latitude).toFixed(2), longitude: Number(WidgetData.location.longitude).toFixed(2) };
    }
    // What a widget shows for `place`: {state, current, hours, name}.
    function get(place) {
        const entry = places[keyOf(place)];
        const name = place && place.name ? place.name : (hereName || "My Location");
        if (!entry) {
            return { state: "loading", current: ({}), hours: [], name: name };
        }
        return { state: entry.state, current: entry.current, hours: entry.hours, name: name };
    }

    function watch(place) {
        const key = keyOf(place);
        if (!places[key]) {
            places[key] = { place: place, state: "loading", current: ({}), hours: [], fetchedAt: 0, watchers: 0 };
        }
        places[key].watchers += 1;
        if (places[key].state !== "ready") {
            fromCache(key);
        }
        if (places[key].fetchedAt === 0 || Date.now() - places[key].fetchedAt > 30 * 60 * 1000) {
            refresh(key);
        }
        if (key === "here") {
            name();
        }
        revision += 1;
    }
    function unwatch(place) {
        const entry = places[keyOf(place)];
        if (entry) {
            entry.watchers = Math.max(0, entry.watchers - 1);
        }
    }

    function hourLabel(time) {
        const hour = parseInt(time.slice(11, 13));
        if (!Look.clockHalves) {
            return (hour < 10 ? "0" : "") + hour;
        }
        return ((hour + 11) % 12 + 1) + (hour < 12 ? "AM" : "PM");
    }

    function refresh(key) {
        const entry = places[key];
        if (!entry) {
            return;
        }
        const where = coordinatesOf(entry.place);
        if (!where) {
            entry.state = "noLocation";
            revision += 1;
            return;
        }
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + where.latitude + "&longitude=" + where.longitude
            + "&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,weather_code,is_day"
            + "&daily=temperature_2m_max,temperature_2m_min&forecast_days=2&timezone=auto"
            + (fahrenheit ? "&temperature_unit=fahrenheit" : "");
        const request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            entry.fetchedAt = Date.now();
            try {
                if (request.status !== 200) {
                    throw new Error("HTTP " + request.status);
                }
                const data = JSON.parse(request.responseText);
                const now = data.current;
                const times = data.hourly.time;
                // From the hour after this one, as the design's columns start.
                const thisHour = now.time.slice(0, 13);
                const first = times.findIndex(t => t.slice(0, 13) > thisHour);
                const next = [];
                for (let i = first; i >= 0 && i < times.length && next.length < 6; i++) {
                    next.push({
                        label: feed.hourLabel(times[i]),
                        temperature: Math.round(data.hourly.temperature_2m[i]),
                        code: data.hourly.weather_code[i],
                        day: data.hourly.is_day[i] === 1
                    });
                }
                entry.current = {
                    temperature: Math.round(now.temperature_2m),
                    code: now.weather_code,
                    day: now.is_day === 1,
                    high: Math.round(data.daily.temperature_2m_max[0]),
                    low: Math.round(data.daily.temperature_2m_min[0])
                };
                entry.hours = next;
                entry.state = "ready";
            } catch (error) {
                console.warn("Weather: no answer from Open-Meteo:", error);
                // What was there before stays; with nothing, the Weather app's last forecast.
                if (entry.state !== "ready" && !feed.fromCache(key)) {
                    entry.state = "failed";
                }
            }
            feed.revision += 1;
        };
        request.open("GET", url);
        request.send();
    }

    // A place from the Weather app's last forecast for it (kept in °C): this hour's weather,
    // today's high and low, and the next six hours. False when there is none, or it does not
    // reach this hour.
    function fromCache(key) {
        const entry = places[key];
        const text = entry ? WidgetData.weatherCache(key) : "";
        if (text === "") {
            return false;
        }
        try {
            const data = JSON.parse(text).forecast;
            const offset = data.utc_offset_seconds || 0;
            const local = new Date(Date.now() + offset * 1000).toISOString().slice(0, 13);
            const times = data.hourly.time;
            const at = times.findIndex(t => t.slice(0, 13) === local);
            if (at < 0) {
                return false;
            }
            const degrees = c => Math.round(fahrenheit ? c * 9 / 5 + 32 : c);
            const next = [];
            for (let i = at + 1; i < times.length && next.length < 6; i++) {
                next.push({
                    label: feed.hourLabel(times[i]),
                    temperature: degrees(data.hourly.temperature_2m[i]),
                    code: data.hourly.weather_code[i],
                    day: data.hourly.is_day[i] === 1
                });
            }
            const today = Math.max(0, data.daily.time.indexOf(local.slice(0, 10)));
            entry.current = {
                temperature: degrees(data.hourly.temperature_2m[at]),
                code: data.hourly.weather_code[at],
                day: data.hourly.is_day[at] === 1,
                high: degrees(data.daily.temperature_2m_max[today]),
                low: degrees(data.daily.temperature_2m_min[today])
            };
            entry.hours = next;
            entry.state = "ready";
            revision += 1;
            return true;
        } catch (error) {
            return false;
        }
    }

    // The town where the computer is, for "My Location"'s widgets to name it as the design's do.
    function name() {
        const where = coordinatesOf(null);
        if (!where) {
            return;
        }
        const key = where.latitude + "," + where.longitude;
        if (hereNameFor === key && hereName !== "") {
            return;
        }
        const request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE || request.status !== 200) {
                return;
            }
            try {
                const data = JSON.parse(request.responseText);
                const address = data.address || {};
                feed.hereName = address.city || address.town || address.village || address.municipality || data.name || "";
                feed.hereNameFor = key;
            } catch (error) {
                console.warn("Weather: no name for this place:", error);
            }
        };
        request.open("GET", "https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=10&accept-language=en&lat="
                     + where.latitude + "&lon=" + where.longitude);
        // Nominatim asks every program to say what it is.
        try {
            request.setRequestHeader("User-Agent", "WaveOS-Shell/1.0 (desktop Weather widget)");
        } catch (error) {
        }
        request.send();
    }

    // Cities whose name starts with `text`, from Open-Meteo's search, handed to `done` as
    // [{name, detail, latitude, longitude}]; an empty list when there are none or no answer.
    function search(text, done) {
        const request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            let found = [];
            try {
                if (request.status === 200) {
                    const data = JSON.parse(request.responseText);
                    found = (data.results || []).map(r => ({
                        name: r.name,
                        detail: [r.admin1, r.country].filter(p => p && p !== r.name).join(", "),
                        latitude: r.latitude,
                        longitude: r.longitude
                    }));
                }
            } catch (error) {
                found = [];
            }
            done(found);
        };
        request.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=8&language=en&format=json&name="
                     + encodeURIComponent(text));
        request.send();
    }

    // What the weather is, in WaveOS's words, from the WMO's code Open-Meteo gives.
    function condition(code, day) {
        if (code === 0) return day ? "Sunny" : "Clear";
        if (code === 1) return day ? "Mostly Sunny" : "Mostly Clear";
        if (code === 2) return "Partly Cloudy";
        if (code === 3) return "Cloudy";
        if (code === 45 || code === 48) return "Foggy";
        if (code >= 51 && code <= 57) return "Drizzle";
        if (code === 66 || code === 67) return "Freezing Rain";
        if (code >= 61 && code <= 65) return code === 65 ? "Heavy Rain" : "Rain";
        if (code >= 71 && code <= 77) return "Snow";
        if (code >= 80 && code <= 82) return "Showers";
        if (code === 85 || code === 86) return "Snow Showers";
        if (code >= 95) return "Thunderstorms";
        return "";
    }
    // The picture for it, from the icon theme.
    function icon(code, day) {
        if (code === 0) return day ? "weather-clear" : "weather-clear-night";
        if (code === 1 || code === 2) return day ? "weather-few-clouds" : "weather-few-clouds-night";
        if (code === 3) return "weather-overcast";
        if (code === 45 || code === 48) return "weather-fog";
        if (code === 56 || code === 57 || code === 66 || code === 67) return "weather-freezing-rain";
        if (code >= 51 && code <= 65) return "weather-showers";
        if (code >= 80 && code <= 82) return "weather-showers-scattered";
        if (code >= 71 && code <= 86) return "weather-snow";
        if (code >= 95) return "weather-storm";
        return "weather-clouds";
    }

    // Every half hour each place still shown is asked again; one that failed, sooner.
    property Timer timer: Timer {
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: {
            for (const key in feed.places) {
                const entry = feed.places[key];
                const wait = entry.state === "failed" ? 5 * 60 * 1000 : 30 * 60 * 1000;
                if (entry.watchers > 0 && Date.now() - entry.fetchedAt > wait) {
                    feed.refresh(key);
                }
            }
        }
    }
}

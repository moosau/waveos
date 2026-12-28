.pragma library

// What Weather makes of Open-Meteo's answers. Everything is fetched in metric units (°C,
// km/h, mm, metres, hPa) and kept so on disk, and turned into the units chosen only when
// shown, so a change of units needs nothing fetched again.

// The forecast asked for: now, every hour of yesterday to ten days ahead, and each day.
function forecastUrl(latitude, longitude) {
    return "https://api.open-meteo.com/v1/forecast?latitude=" + latitude + "&longitude=" + longitude
        + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,"
        + "pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m"
        + "&hourly=temperature_2m,weather_code,is_day,precipitation_probability,precipitation,visibility,uv_index,"
        + "dew_point_2m,pressure_msl"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,"
        + "precipitation_sum,precipitation_probability_max"
        + "&timezone=auto&past_days=1&forecast_days=10";
}
function airUrl(latitude, longitude) {
    return "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" + latitude + "&longitude=" + longitude
        + "&current=us_aqi,pm2_5,pm10,ozone&hourly=us_aqi&past_days=1&forecast_days=1&timezone=auto";
}
function searchUrl(text) {
    return "https://geocoding-api.open-meteo.com/v1/search?count=12&language=en&format=json&name=" + encodeURIComponent(text);
}

// A place's key: the file its forecast is kept in, shared with the desktop's widgets.
function keyOf(place) {
    if (!place || place.here)
        return "here";
    return Number(place.latitude).toFixed(2) + "," + Number(place.longitude).toFixed(2);
}

// ---- conditions -----------------------------------------------------------------------

// What the weather is, in WaveOS's words, from the WMO code Open-Meteo gives.
function condition(code, day) {
    if (code === 0) return day ? "Sunny" : "Clear";
    if (code === 1) return day ? "Mostly Sunny" : "Mostly Clear";
    if (code === 2) return "Partly Cloudy";
    if (code === 3) return "Cloudy";
    if (code === 45 || code === 48) return "Foggy";
    if (code >= 51 && code <= 55) return "Drizzle";
    if (code === 56 || code === 57) return "Freezing Drizzle";
    if (code === 66 || code === 67) return "Freezing Rain";
    if (code === 61 || code === 63) return "Rain";
    if (code === 65) return "Heavy Rain";
    if (code === 71 || code === 73) return "Snow";
    if (code === 75) return "Heavy Snow";
    if (code === 77) return "Flurries";
    if (code >= 80 && code <= 82) return code === 82 ? "Heavy Rain" : "Showers";
    if (code === 85 || code === 86) return "Snow Showers";
    if (code === 95) return "Thunderstorms";
    if (code >= 96) return "Thunderstorms";
    return "";
}

// The picture for it (icons/).
function icon(code, day) {
    if (code === 0) return day ? "sun" : "moon";
    if (code === 1 || code === 2) return day ? "cloud-sun" : "cloud-moon";
    if (code === 3) return "cloud";
    if (code === 45 || code === 48) return "fog";
    if (code >= 51 && code <= 55) return "cloud-drizzle";
    if (code === 56 || code === 57 || code === 66 || code === 67) return "cloud-sleet";
    if (code === 61 || code === 63 || code === 80 || code === 81) return "cloud-rain";
    if (code === 65 || code === 82) return "cloud-heavyrain";
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "cloud-snow";
    if (code >= 95) return "cloud-bolt";
    return "cloud";
}

// The sky drawn behind it: clear, partly (clouds over a clear sky), cloudy, rain, snow,
// fog or storm.
function sky(code) {
    if (code === 0) return "clear";
    if (code === 1 || code === 2) return "partly";
    if (code === 3) return "cloudy";
    if (code === 45 || code === 48) return "fog";
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
    if (code >= 95) return "storm";
    if (code >= 51) return "rain";
    return "cloudy";
}

// ---- units ------------------------------------------------------------------------------

function temperature(celsius, fahrenheit) {
    if (celsius === undefined || celsius === null || isNaN(celsius))
        return "--";
    return Math.round(fahrenheit ? celsius * 9 / 5 + 32 : celsius);
}
function degrees(celsius, fahrenheit) {
    return temperature(celsius, fahrenheit) + "°";
}
function speed(kmh, imperial) {
    return imperial ? Math.round(kmh / 1.609344) : Math.round(kmh);
}
function speedUnit(imperial) {
    return imperial ? "mph" : "km/h";
}
function rain(mm, imperial) {
    if (imperial)
        return (mm / 25.4).toFixed(mm / 25.4 < 1 ? 2 : 1) + "″";
    return (mm < 10 ? Math.round(mm * 10) / 10 : Math.round(mm)) + " mm";
}
function distance(metres, imperial) {
    if (imperial) {
        const miles = metres / 1609.344;
        return (miles < 10 ? Math.round(miles * 10) / 10 : Math.round(miles)) + " mi";
    }
    const km = metres / 1000;
    return (km < 10 ? Math.round(km * 10) / 10 : Math.round(km)) + " km";
}
function pressure(hpa, imperial) {
    return imperial ? (hpa * 0.0295299830714).toFixed(2) : String(Math.round(hpa));
}
function pressureUnit(imperial) {
    return imperial ? "inHg" : "hPa";
}

// ---- time -------------------------------------------------------------------------------

// Open-Meteo's times are the place's own wall-clock times ("2026-12-02T14:00"); the place's
// "now" in the same form is the present moment moved by its offset from UTC.
function placeNow(data) {
    const offset = data && data.utc_offset_seconds !== undefined ? data.utc_offset_seconds : 0;
    return new Date(Date.now() + offset * 1000);
}
function stamp(date) {
    // As Open-Meteo writes a time, from a Date whose UTC fields are the place's.
    const two = n => (n < 10 ? "0" : "") + n;
    return date.getUTCFullYear() + "-" + two(date.getUTCMonth() + 1) + "-" + two(date.getUTCDate()) + "T"
        + two(date.getUTCHours()) + ":" + two(date.getUTCMinutes());
}
function parseStamp(text) {
    // "2026-12-02T14:00" as a Date whose UTC fields are those numbers.
    return new Date(Date.UTC(parseInt(text.slice(0, 4)), parseInt(text.slice(5, 7)) - 1, parseInt(text.slice(8, 10)),
                             parseInt(text.slice(11, 13) || "0"), parseInt(text.slice(14, 16) || "0")));
}
function hourLabel(hour, halves) {
    if (!halves)
        return (hour < 10 ? "0" : "") + hour;
    return ((hour + 11) % 12 + 1) + (hour < 12 ? "AM" : "PM");
}
function clockLabel(text, halves) {
    // "06:41" or "6:41 AM", from Open-Meteo's time.
    const hour = parseInt(text.slice(11, 13));
    const minute = text.slice(14, 16);
    if (!halves)
        return (hour < 10 ? "0" : "") + hour + ":" + minute;
    return ((hour + 11) % 12 + 1) + ":" + minute + (hour < 12 ? " AM" : " PM");
}
function placeTime(data, halves) {
    // The time at the place now, as a city's card shows it.
    return clockLabel(stamp(placeNow(data)), halves);
}
const dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

// The index of the hour now in the hourly series.
function hourIndex(data) {
    const now = stamp(placeNow(data)).slice(0, 13);
    const times = data.hourly.time;
    for (let i = 0; i < times.length; i++) {
        if (times[i].slice(0, 13) === now)
            return i;
    }
    return 0;
}
function todayIndex(data) {
    const today = stamp(placeNow(data)).slice(0, 10);
    const index = data.daily.time.indexOf(today);
    return index < 0 ? 0 : index;
}

// ---- what is shown ----------------------------------------------------------------------

// The header and a card: {temperature, code, day, condition, high, low}.
function current(data) {
    const today = todayIndex(data);
    return {
        temperature: data.current.temperature_2m,
        code: data.current.weather_code,
        day: data.current.is_day === 1,
        condition: condition(data.current.weather_code, data.current.is_day === 1),
        high: data.daily.temperature_2m_max[today],
        low: data.daily.temperature_2m_min[today]
    };
}

// The hourly strip: "Now" and the next 24 hours, with the sunrise and sunset among them,
// as WaveOS shows them: [{label, value, icon, chance, kind}], kind being "hour", "sunrise" or
// "sunset".
function hours(data, fahrenheit, halves) {
    const first = hourIndex(data);
    const h = data.hourly;
    const list = [];
    const last = Math.min(h.time.length - 1, first + 24);
    for (let i = first; i <= last; i++) {
        const day = h.is_day[i] === 1;
        list.push({
            kind: "hour",
            label: i === first ? "Now" : hourLabel(parseInt(h.time[i].slice(11, 13)), halves),
            value: degrees(i === first ? data.current.temperature_2m : h.temperature_2m[i], fahrenheit),
            icon: icon(i === first ? data.current.weather_code : h.weather_code[i], i === first ? data.current.is_day === 1 : day),
            chance: h.precipitation_probability ? h.precipitation_probability[i] : 0,
            time: h.time[i]
        });
    }
    // Sunrises and sunsets within the strip, each after the hour it falls in.
    const from = h.time[first];
    const to = h.time[last].slice(0, 13) + ":59";
    const events = [];
    for (let d = 0; d < data.daily.time.length; d++) {
        if (data.daily.sunrise[d] > from && data.daily.sunrise[d] <= to)
            events.push({ kind: "sunrise", time: data.daily.sunrise[d] });
        if (data.daily.sunset[d] > from && data.daily.sunset[d] <= to)
            events.push({ kind: "sunset", time: data.daily.sunset[d] });
    }
    for (const e of events) {
        let at = list.length;
        for (let i = 0; i < list.length; i++) {
            if (list[i].kind === "hour" && list[i].time.slice(0, 13) === e.time.slice(0, 13)) {
                at = i + 1;
                break;
            }
        }
        list.splice(at, 0, {
            kind: e.kind,
            label: clockLabel(e.time, halves),
            value: e.kind === "sunrise" ? "Sunrise" : "Sunset",
            icon: e.kind,
            chance: 0,
            time: e.time
        });
    }
    return list;
}

// The sentence above the hourly strip.
function summary(data, imperial) {
    const h = data.hourly;
    const first = hourIndex(data);
    const nowSky = sky(data.current.weather_code);
    let sentence = "";
    for (let i = first + 1; i < Math.min(h.time.length, first + 24); i++) {
        if (sky(h.weather_code[i]) !== nowSky) {
            const text = condition(h.weather_code[i], h.is_day[i] === 1);
            const hour = parseInt(h.time[i].slice(11, 13));
            sentence = text + " conditions expected around " + hourLabel(hour, true) + ".";
            break;
        }
    }
    if (sentence === "")
        sentence = condition(data.current.weather_code, data.current.is_day === 1) + " conditions will continue for the rest of the day.";
    const gusts = data.current.wind_gusts_10m;
    if (gusts !== undefined && gusts >= 15)
        sentence += " Wind gusts are up to " + speed(gusts, imperial) + " " + speedUnit(imperial) + ".";
    return sentence;
}

// The ten days: [{label, icon, chance, low, high}], and the coldest and warmest of them for
// the bars' scale.
function days(data) {
    const d = data.daily;
    const today = todayIndex(data);
    const list = [];
    let coldest = Infinity;
    let warmest = -Infinity;
    for (let i = today; i < d.time.length && list.length < 10; i++) {
        const date = parseStamp(d.time[i]);
        list.push({
            label: i === today ? "Today" : dayNames[date.getUTCDay()],
            icon: icon(d.weather_code[i], true),
            chance: d.precipitation_probability_max ? d.precipitation_probability_max[i] : 0,
            low: d.temperature_2m_min[i],
            high: d.temperature_2m_max[i],
            today: i === today
        });
        coldest = Math.min(coldest, d.temperature_2m_min[i]);
        warmest = Math.max(warmest, d.temperature_2m_max[i]);
    }
    return { list: list, coldest: coldest, warmest: warmest };
}

// The colour of a temperature on a range bar, as WaveOS's: blue when freezing, through green
// and yellow, to orange and red when hot.
function temperatureColor(celsius) {
    const stops = [[-10, [0.36, 0.55, 1.0]], [0, [0.35, 0.78, 0.98]], [10, [0.44, 0.86, 0.6]], [20, [0.98, 0.84, 0.26]],
                   [28, [0.99, 0.62, 0.2]], [36, [0.98, 0.33, 0.25]]];
    if (celsius <= stops[0][0])
        return stops[0][1];
    for (let i = 1; i < stops.length; i++) {
        if (celsius <= stops[i][0]) {
            const t = (celsius - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]);
            const a = stops[i - 1][1], b = stops[i][1];
            return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
        }
    }
    return stops[stops.length - 1][1];
}

// The UV index's words, as WaveOS's.
function uvLevel(index) {
    if (index < 3) return "Low";
    if (index < 6) return "Moderate";
    if (index < 8) return "High";
    if (index < 11) return "Very High";
    return "Extreme";
}
function uvAdvice(data) {
    const d = data.daily;
    const today = todayIndex(data);
    const max = d.uv_index_max[today];
    if (max < 3)
        return "Low for the rest of the day.";
    // The hours today it is 3 or more.
    const h = data.hourly;
    let from = -1, to = -1;
    for (let i = 0; i < h.time.length; i++) {
        if (h.time[i].slice(0, 10) !== d.time[today])
            continue;
        if (h.uv_index[i] >= 3) {
            if (from < 0) from = i;
            to = i;
        }
    }
    if (from >= 0)
        return "Use sun protection " + hourLabel(parseInt(h.time[from].slice(11, 13)), true) + "–"
            + hourLabel(parseInt(h.time[to].slice(11, 13)) + 1, true) + ".";
    return "Use sun protection today.";
}

// The air quality's words for the US index, and where it is on the bar (0 to 1).
function aqiLevel(index) {
    if (index <= 50) return "Good";
    if (index <= 100) return "Moderate";
    if (index <= 150) return "Unhealthy for Sensitive Groups";
    if (index <= 200) return "Unhealthy";
    if (index <= 300) return "Very Unhealthy";
    return "Hazardous";
}
function aqiAdvice(air) {
    const now = air.current.us_aqi;
    // Yesterday at this hour, for the comparison WaveOS makes.
    const h = air.hourly;
    let then = -1;
    if (h && h.time) {
        const before = new Date(placeNow(air).getTime() - 24 * 3600 * 1000);
        const at = h.time.indexOf(stamp(before).slice(0, 13) + ":00");
        if (at >= 0)
            then = h.us_aqi[at];
    }
    let text = "Air quality index is " + Math.round(now) + ", which is ";
    if (then < 0)
        return aqiLevel(now) === "Good" ? "Air quality is good." : "Air quality index is " + Math.round(now) + ".";
    if (Math.abs(now - then) < 10)
        text += "similar to yesterday at about this time.";
    else if (now > then)
        text += "higher than yesterday at about this time.";
    else
        text += "lower than yesterday at about this time.";
    return text;
}

// The wind's direction in compass words.
function compass(degreesFrom) {
    const names = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"];
    return names[Math.round(((degreesFrom % 360) + 360) % 360 / 22.5) % 16];
}

// Rain over the last 24 hours, and expected in the next.
function rainPast(data) {
    const h = data.hourly;
    const now = hourIndex(data);
    let sum = 0;
    for (let i = Math.max(0, now - 23); i <= now; i++)
        sum += h.precipitation[i] || 0;
    return sum;
}
function rainNext(data) {
    const h = data.hourly;
    const now = hourIndex(data);
    let sum = 0;
    for (let i = now + 1; i < Math.min(h.time.length, now + 25); i++)
        sum += h.precipitation[i] || 0;
    return sum;
}

function feelsLikeNote(data) {
    const real = data.current.temperature_2m;
    const felt = data.current.apparent_temperature;
    if (felt < real - 1.5)
        return "Wind is making it feel colder.";
    if (felt > real + 1.5)
        return "Humidity is making it feel warmer.";
    return "Similar to the actual temperature.";
}
function humidityNote(data, fahrenheit) {
    const dew = data.hourly.dew_point_2m[hourIndex(data)];
    return "The dew point is " + degrees(dew, fahrenheit) + " right now.";
}
function visibilityNote(metres) {
    if (metres >= 10000) return "Perfectly clear view.";
    if (metres >= 5000) return "Clear view.";
    if (metres >= 2000) return "Haze is affecting visibility.";
    return "Fog is affecting visibility.";
}
function pressureTrend(data) {
    const h = data.hourly;
    const now = hourIndex(data);
    if (now < 3)
        return "steady";
    const change = h.pressure_msl[now] - h.pressure_msl[now - 3];
    return change > 1 ? "rising" : change < -1 ? "falling" : "steady";
}

// "Updated 10:42", "Updated yesterday", as the foot of the forecast says it.
function updatedText(fetchedAt, halves) {
    if (!fetchedAt)
        return "";
    const then = new Date(fetchedAt);
    const minutes = Math.round((Date.now() - fetchedAt) / 60000);
    if (minutes < 1)
        return "Updated just now";
    if (minutes < 60)
        return "Updated " + minutes + (minutes === 1 ? " minute ago" : " minutes ago");
    const two = n => (n < 10 ? "0" : "") + n;
    const clock = halves ? ((then.getHours() + 11) % 12 + 1) + ":" + two(then.getMinutes()) + (then.getHours() < 12 ? " AM" : " PM")
                         : two(then.getHours()) + ":" + two(then.getMinutes());
    const today = new Date();
    if (then.toDateString() === today.toDateString())
        return "Updated " + clock;
    const yesterday = new Date(today.getTime() - 24 * 3600 * 1000);
    if (then.toDateString() === yesterday.toDateString())
        return "Updated yesterday at " + clock;
    return "Updated " + then.toLocaleDateString(Qt.locale(), "d MMM") + " at " + clock;
}

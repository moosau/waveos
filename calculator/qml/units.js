.pragma library

// The units Convert mode converts between, by kind.
// Each is `name` as the menu lists it, `short` as shown under the number, and `size`, how
// many of the kind's first unit one is; temperatures are worked out apart, and currencies
// from the day's rates, which convert takes with them. The figures are the ones Search
// converts with (shell/src/Calculator.cpp).
const kinds = [
    { name: "Angle", units: [
        { name: "Degrees", short: "°", size: 1 },
        { name: "Radians", short: "rad", size: 180 / Math.PI },
        { name: "Gradians", short: "grad", size: 0.9 },
        { name: "Turns", short: "turns", size: 360 } ] },
    { name: "Area", units: [
        { name: "Square Metres", short: "m²", size: 1 },
        { name: "Square Centimetres", short: "cm²", size: 1e-4 },
        { name: "Square Kilometres", short: "km²", size: 1e6 },
        { name: "Square Feet", short: "ft²", size: 0.09290304 },
        { name: "Square Miles", short: "mi²", size: 2589988.110336 },
        { name: "Acres", short: "ac", size: 4046.8564224 },
        { name: "Hectares", short: "ha", size: 1e4 } ] },
    // The dollar the day's rates are quoted in, the euro after it, then the rest in the
    // order a menu lists them. Each has the `code` the rates name it by.
    { name: "Currency", units: [
        { name: "US Dollar", short: "USD", code: "USD" },
        { name: "Euro", short: "EUR", code: "EUR" },
        { name: "Australian Dollar", short: "AUD", code: "AUD" },
        { name: "Brazilian Real", short: "BRL", code: "BRL" },
        { name: "Canadian Dollar", short: "CAD", code: "CAD" },
        { name: "Swiss Franc", short: "CHF", code: "CHF" },
        { name: "Chinese Yuan", short: "CNY", code: "CNY" },
        { name: "Czech Koruna", short: "CZK", code: "CZK" },
        { name: "Danish Krone", short: "DKK", code: "DKK" },
        { name: "British Pound", short: "GBP", code: "GBP" },
        { name: "Hong Kong Dollar", short: "HKD", code: "HKD" },
        { name: "Hungarian Forint", short: "HUF", code: "HUF" },
        { name: "Indonesian Rupiah", short: "IDR", code: "IDR" },
        { name: "Israeli New Shekel", short: "ILS", code: "ILS" },
        { name: "Indian Rupee", short: "INR", code: "INR" },
        { name: "Icelandic Krona", short: "ISK", code: "ISK" },
        { name: "Japanese Yen", short: "JPY", code: "JPY" },
        { name: "South Korean Won", short: "KRW", code: "KRW" },
        { name: "Mexican Peso", short: "MXN", code: "MXN" },
        { name: "Malaysian Ringgit", short: "MYR", code: "MYR" },
        { name: "Norwegian Krone", short: "NOK", code: "NOK" },
        { name: "New Zealand Dollar", short: "NZD", code: "NZD" },
        { name: "Philippine Peso", short: "PHP", code: "PHP" },
        { name: "Polish Zloty", short: "PLN", code: "PLN" },
        { name: "Romanian Leu", short: "RON", code: "RON" },
        { name: "Swedish Krona", short: "SEK", code: "SEK" },
        { name: "Singapore Dollar", short: "SGD", code: "SGD" },
        { name: "Thai Baht", short: "THB", code: "THB" },
        { name: "Turkish Lira", short: "TRY", code: "TRY" },
        { name: "South African Rand", short: "ZAR", code: "ZAR" } ] },
    { name: "Data", units: [
        { name: "Bytes", short: "B", size: 1 },
        { name: "Bits", short: "bit", size: 0.125 },
        { name: "Kilobytes", short: "KB", size: 1e3 },
        { name: "Megabytes", short: "MB", size: 1e6 },
        { name: "Gigabytes", short: "GB", size: 1e9 },
        { name: "Terabytes", short: "TB", size: 1e12 },
        { name: "Kibibytes", short: "KiB", size: 1024 },
        { name: "Mebibytes", short: "MiB", size: 1048576 },
        { name: "Gibibytes", short: "GiB", size: 1073741824 } ] },
    { name: "Energy", units: [
        { name: "Joules", short: "J", size: 1 },
        { name: "Kilojoules", short: "kJ", size: 1000 },
        { name: "Calories", short: "cal", size: 4.184 },
        { name: "Kilocalories", short: "kcal", size: 4184 },
        { name: "Watt-hours", short: "Wh", size: 3600 },
        { name: "Kilowatt-hours", short: "kWh", size: 3.6e6 },
        { name: "British Thermal Units", short: "BTU", size: 1055.05585262 } ] },
    { name: "Length", units: [
        { name: "Metres", short: "m", size: 1 },
        { name: "Millimetres", short: "mm", size: 0.001 },
        { name: "Centimetres", short: "cm", size: 0.01 },
        { name: "Kilometres", short: "km", size: 1000 },
        { name: "Inches", short: "in", size: 0.0254 },
        { name: "Feet", short: "ft", size: 0.3048 },
        { name: "Yards", short: "yd", size: 0.9144 },
        { name: "Miles", short: "mi", size: 1609.344 },
        { name: "Nautical Miles", short: "nmi", size: 1852 } ] },
    { name: "Power", units: [
        { name: "Watts", short: "W", size: 1 },
        { name: "Kilowatts", short: "kW", size: 1000 },
        { name: "Megawatts", short: "MW", size: 1e6 },
        { name: "Horsepower", short: "hp", size: 745.69987158227 } ] },
    { name: "Pressure", units: [
        { name: "Pascals", short: "Pa", size: 1 },
        { name: "Kilopascals", short: "kPa", size: 1000 },
        { name: "Bars", short: "bar", size: 1e5 },
        { name: "Atmospheres", short: "atm", size: 101325 },
        { name: "Pounds per Square Inch", short: "psi", size: 6894.757293168 },
        { name: "Millimetres of Mercury", short: "mmHg", size: 133.322387415 } ] },
    { name: "Speed", units: [
        { name: "Metres per Second", short: "m/s", size: 1 },
        { name: "Kilometres per Hour", short: "km/h", size: 1 / 3.6 },
        { name: "Miles per Hour", short: "mph", size: 0.44704 },
        { name: "Knots", short: "kn", size: 0.514444 },
        { name: "Feet per Second", short: "ft/s", size: 0.3048 } ] },
    { name: "Temperature", units: [
        { name: "Celsius", short: "°C", size: 0 },
        { name: "Fahrenheit", short: "°F", size: 1 },
        { name: "Kelvin", short: "K", size: 2 } ] },
    { name: "Time", units: [
        { name: "Seconds", short: "s", size: 1 },
        { name: "Milliseconds", short: "ms", size: 0.001 },
        { name: "Minutes", short: "min", size: 60 },
        { name: "Hours", short: "hr", size: 3600 },
        { name: "Days", short: "d", size: 86400 },
        { name: "Weeks", short: "wk", size: 604800 },
        // A year of 365 days, and a month a twelfth of it: the reference shows 525,600
        // minutes as 1 year.
        { name: "Months", short: "mo", size: 2628000 },
        { name: "Years", short: "yr", size: 31536000 } ] },
    { name: "Volume", units: [
        { name: "Litres", short: "L", size: 1 },
        { name: "Millilitres", short: "mL", size: 0.001 },
        { name: "Cubic Metres", short: "m³", size: 1000 },
        { name: "US Gallons", short: "gal", size: 3.785411784 },
        { name: "US Quarts", short: "qt", size: 0.946352946 },
        { name: "US Pints", short: "pt", size: 0.473176473 },
        { name: "US Cups", short: "cup", size: 0.2365882365 },
        { name: "US Fluid Ounces", short: "fl oz", size: 0.0295735295625 },
        { name: "Tablespoons", short: "tbsp", size: 0.01478676478125 },
        { name: "Teaspoons", short: "tsp", size: 0.00492892159375 } ] },
    { name: "Weight and Mass", units: [
        { name: "Kilograms", short: "kg", size: 1 },
        { name: "Grams", short: "g", size: 0.001 },
        { name: "Milligrams", short: "mg", size: 1e-6 },
        { name: "Tonnes", short: "t", size: 1000 },
        { name: "Ounces", short: "oz", size: 0.028349523125 },
        { name: "Pounds", short: "lb", size: 0.45359237 },
        { name: "Stones", short: "st", size: 6.35029318 } ] }
];

function unit(kind, index) {
    const units = kinds[kind] ? kinds[kind].units : kinds[0].units;
    return units[Math.max(0, Math.min(units.length - 1, index))];
}

// `value` in the kind's unit `from`, in its unit `to`. `rates` is the day's exchange rates
// for Currency: the units of each currency one US dollar is.
function convert(kind, from, to, value, rates) {
    const a = unit(kind, from);
    const b = unit(kind, to);
    if (kinds[kind] && kinds[kind].name === "Temperature") {
        const toCelsius = [v => v, v => (v - 32) * 5 / 9, v => v - 273.15];
        const fromCelsius = [v => v, v => v * 9 / 5 + 32, v => v + 273.15];
        return fromCelsius[b.size](toCelsius[a.size](value));
    }
    if (kinds[kind] && kinds[kind].name === "Currency") {
        const perDollar = code => code === "USD" ? 1 : (rates && rates[code] > 0 ? Number(rates[code]) : NaN);
        const fromRate = perDollar(a.code);
        const toRate = perDollar(b.code);
        // Without a rate the conversion is not known.
        return value / fromRate * toRate;
    }
    return value * a.size / b.size;
}

// A conversion as it is shown: to six figures (5 km is 3.10686 mi), as a conversion's
// later digits are only the factors' rounding, but never fewer than the whole number has.
function rounded(value) {
    if (!isFinite(value) || value === 0) {
        return value;
    }
    const whole = Math.floor(Math.log10(Math.abs(value))) + 1;
    return Number(value.toPrecision(Math.min(15, Math.max(6, whole))));
}

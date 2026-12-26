import QtQml
import "../qml/programmer.js" as P
import "../qml/engine.js" as Engine
import "../qml/units.js" as Units

// Checks of what the calculator works out, apart from how it looks: Programmer mode's
// 64-bit arithmetic and keys, Convert's units, and a few of Basic's. Run with
//   QT_QPA_PLATFORM=offscreen qml6 calculator/tests/tst_engine.qml
// It writes each check that fails and a count, and exits 1 if any failed.
QtObject {
    id: test

    property int passed: 0
    property int failed: 0

    function check(name, got, want) {
        if (String(got) === String(want)) {
            ++passed;
        } else {
            ++failed;
            console.log("FAIL " + name + ": got " + got + ", want " + want);
        }
    }

    // The display after the keys, in a base.
    function keys(list, base) {
        let s = P.setBase(P.initial(), base || 10);
        for (const k of list) {
            s = P.press(s, k);
        }
        return s;
    }
    function shows(list, base) {
        return P.displayText(keys(list, base));
    }
    function basic(list) {
        let s = Engine.initial();
        for (const k of list) {
            s = Engine.press(s, k);
        }
        return Engine.displayText(s);
    }
    function converted(kind, from, to, value, rates) {
        const k = Units.kinds.findIndex(x => x.name === kind);
        const units = Units.kinds[k].units;
        const a = units.findIndex(u => u.short === from);
        const b = units.findIndex(u => u.short === to);
        return Units.rounded(Units.convert(k, a, b, value, rates));
    }

    Component.onCompleted: {
        P.setLocale(",");
        Engine.setLocale(".", ",");

        // The pieces.
        check("fromNumber -1", P.hex(P.fromNumber(-1)), "FFFFFFFFFFFFFFFF");
        check("toNumber 2^53", P.toNumber(P.fromNumber(9007199254740992), false), 9007199254740992);
        check("toText max", P.toText([0xffff, 0xffff, 0xffff, 0xffff], 16), "FFFFFFFFFFFFFFFF");
        check("toText min signed", P.toText([0, 0, 0, 0x8000], 10), "-9223372036854775808");
        check("toText unsigned dec", P.toText([0xffff, 0xffff, 0xffff, 0xffff], 0), "18446744073709551615");
        check("fromText overflow", P.fromText("10000000000000000", 16), null);
        check("fromText octal max", P.hex(P.fromText("1777777777777777777777", 8)), "FFFFFFFFFFFFFFFF");
        check("fromText octal over", P.fromText("2000000000000000000000", 8), null);

        // Typing in each base, and its limits.
        check("hex typing", shows(["1", "F", "3", "0", "8"], 16), "1F308");
        check("hex FF 00", shows(["FF", "00"], 16), "FF00");
        check("A in decimal ignored", shows(["1", "A", "2"], 10), "12");
        check("8 in octal ignored", shows(["7", "8", "1"], 8), "71");
        check("decimal grouping", shows(["1", "2", "3", "4", "5", "6", "7"], 10), "1,234,567");
        check("hex 16 digits max", shows(["F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "1"], 16),
              "FFFFFFFFFFFFFFFF");
        check("decimal max positive", shows("92233720368547758079".split(""), 10), "9,223,372,036,854,775,807");

        // Arithmetic, wrapping at 64 bits; division truncates.
        check("99 ÷ 10", shows(["9", "9", "÷", "1", "0", "="]), "9");
        check("-7 ÷ 2", shows(["7", "NEG", "÷", "2", "="]), "-3");
        check("-7 mod 3", shows(["7", "NEG", "mod", "3", "="]), "-1");
        check("2 + 3 × 4", shows(["2", "+", "3", "×", "4", "="]), "14");
        check("0 − 1 dec", shows(["0", "−", "1", "="]), "-1");
        check("0 − 1 hex", shows(["0", "−", "1", "="], 16), "FFFFFFFFFFFFFFFF");
        check("max + 1 wraps", shows(["F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "F", "+", "1", "="], 16), "0");
        check("big multiply", shows(["1", "0", "0", "0", "0", "0", "0", "0", "0", "×", "1", "0", "0", "0", "0", "0", "0", "0", "0", "="], 16),
              "0");
        check("multiply wraps", shows(["F", "F", "F", "F", "F", "F", "F", "F", "F", "×", "1", "0", "0", "0", "0", "0", "0", "0", "0", "="], 16),
              "FFFFFFFF00000000");
        check("÷ 0 is an error", shows(["5", "÷", "0", "="]), "Error");
        check("error, then digit", shows(["5", "÷", "0", "=", "7"]), "7");
        check("= again", shows(["2", "+", "3", "=", "="]), "8");
        check("brackets", shows(["(", "2", "+", "3", ")", "×", "4", "="]), "20");

        // Bitwise.
        check("AND", shows(["F", "0", "AND", "3", "C", "="], 16), "30");
        check("OR", shows(["F", "0", "OR", "0", "F", "="], 16), "FF");
        check("XOR", shows(["F", "F", "XOR", "0", "F", "="], 16), "F0");
        check("NOR", shows(["0", "NOR", "0", "="], 16), "FFFFFFFFFFFFFFFF");
        check("NOT", shows(["0", "NOT"], 16), "FFFFFFFFFFFFFFFF");
        check("NOT dec", shows(["5", "NOT"]), "-6");
        check("NEG", shows(["5", "NEG"], 16), "FFFFFFFFFFFFFFFB");
        check("AND before OR", shows(["1", "OR", "6", "AND", "3", "="]), "3");

        // Shifts, rotations and flips.
        check("<<", shows(["1", "shiftLeft"], 16), "2");
        check(">>", shows(["8", "shiftRight"], 16), "4");
        check(">> logical", shows(["0", "NOT", "shiftRight"], 16), "7FFFFFFFFFFFFFFF");
        check("X<<Y", shows(["1", "shiftLeftY", "4", "0", "="], 10), "1,099,511,627,776");
        check("X<<Y 63", shows(["1", "shiftLeftY", "3", "F", "="], 16), "8000000000000000");
        check("X<<Y 64", shows(["1", "shiftLeftY", "4", "0", "="], 16), "0");
        check("X>>Y", shows(["F", "0", "0", "shiftRightY", "8", "="], 16), "F");
        check("RoL top bit", shows(["8", "0", "0", "0", "0", "0", "0", "0", "0", "0", "0", "0", "0", "0", "0", "1", "RoL"], 16), "3");
        check("RoR low bit", shows(["1", "RoR"], 16), "8000000000000000");
        check("flip8", shows(["1", "2", "3", "4", "flip8"], 16), "3412000000000000");
        check("flip16", shows(["1", "2", "3", "4", "flip16"], 16), "1234000000000000");
        check("flip8 twice", shows(["A", "B", "C", "D", "E", "F", "flip8", "flip8"], 16), "ABCDEF");

        // Bases and bits.
        let s = keys(["2", "5", "5"], 10);
        check("dec to hex", P.displayText(P.setBase(s, 16)), "FF");
        check("dec to oct", P.displayText(P.setBase(s, 8)), "377");
        check("bits of 5", P.bitsText(keys(["5"])).slice(-4), "0101");
        check("toggle bit 63", P.displayText(P.toggleBit(P.setBase(P.initial(), 16), 63)), "8000000000000000");
        check("toggle bit 0 of 4", P.displayText(P.toggleBit(keys(["4"]), 0)), "5");
        check("back", shows(["1", "2", "3", "back"]), "12");
        check("back takes the operator", shows(["1", "2", "+", "back", "3"]), "123");
        check("escape clears the entry", shows(["7", "+", "2", "escape", "3", "="]), "10");

        // Characters.
        check("ASCII A", P.character(keys(["6", "5"]), false), "A");
        check("ASCII past 127", P.character(keys(["2", "3", "3"]), false), "");
        check("Unicode rainbow", P.character(keys(["1", "F", "3", "0", "8"], 16), true), "🌈");

        // Recall from Basic, paste.
        check("recall truncates", P.displayText(P.recall(P.initial(), 12.9)), "12");
        check("recall negative", P.displayText(P.recall(P.initial(), -3.5)), "-3");
        check("paste hex", P.displayText(P.paste(P.setBase(P.initial(), 16), "0xdeadBEEF")), "DEADBEEF");
        check("paste bad", P.displayText(P.paste(P.initial(), "12G")), "0");

        // Convert.
        check("5 km in mi", converted("Length", "km", "mi", 5), 3.10686);
        check("100 °C in °F", converted("Temperature", "°C", "°F", 100), 212);
        check("1 lb in kg", converted("Weight and Mass", "lb", "kg", 1), 0.453592);
        check("1 GiB in MB", converted("Data", "GiB", "MB", 1), 1073.74);
        check("1 atm in psi", converted("Pressure", "atm", "psi", 1), 14.6959);
        check("π rad in °", converted("Angle", "rad", "°", Math.PI), 180);
        check("1 gal in L", converted("Volume", "gal", "L", 1), 3.78541);
        check("1 ac in m²", converted("Area", "ac", "m²", 1), 4046.86);
        check("100 km/h in mph", converted("Speed", "km/h", "mph", 100), 62.1371);
        check("1 d in min", converted("Time", "d", "min", 1), 1440);
        check("525,600 min in yr", converted("Time", "min", "yr", 525600), 1);
        check("big whole number kept", converted("Data", "B", "KB", 123456789012), 123456789);
        check("1 kWh in kJ", converted("Energy", "kWh", "kJ", 1), 3600);
        check("1 hp in W", converted("Power", "hp", "W", 1), 745.7);

        // Currency: the rates are the units of a currency one dollar is, and the day's are
        // the ones convert is handed. Without them there is no conversion.
        const rates = { EUR: 0.8, GBP: 0.5, JPY: 150 };
        check("10 USD in EUR", converted("Currency", "USD", "EUR", 10, rates), 8);
        check("10 EUR in USD", converted("Currency", "EUR", "USD", 10, rates), 12.5);
        check("1 GBP in EUR", converted("Currency", "GBP", "EUR", 1, rates), 1.6);
        check("100 USD in JPY", converted("Currency", "USD", "JPY", 100, rates), 15000);
        check("1 USD in USD", converted("Currency", "USD", "USD", 1, rates), 1);
        check("no rates, no conversion",
              isNaN(converted("Currency", "USD", "EUR", 10, {})), true);

        // The kinds as the menu lists them, and Time where Convert starts.
        check("categories", Units.kinds.map(k => k.name).join(", "),
              "Angle, Area, Currency, Data, Energy, Length, Power, Pressure, Speed, Temperature, Time, Volume, Weight and Mass");
        check("Time's place", Units.kinds[10].name, "Time");

        // Basic, as it was.
        check("basic 0.1 + 0.2", basic(["0", ".", "1", "+", "0", ".", "2", "="]), "0.3");
        check("basic order", basic(["2", "+", "3", "×", "4", "="]), "14");
        check("basic 1 ÷ 3", basic(["1", "÷", "3", "="]), "0.333333333333333");

        console.log((failed ? "FAILED " : "OK ") + passed + " passed, " + failed + " failed");
        Qt.exit(failed ? 1 : 0);
    }
}

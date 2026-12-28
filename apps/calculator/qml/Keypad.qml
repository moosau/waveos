pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// The keys, in rows: Basic's four columns, and in Scientific six more of functions at
// their left: ⌫, C (AC when there is nothing to clear) and % along the top, +/− before the
// 0. 2nd swaps some functions for their inverses, as the keys then say. Programmer has
// seven columns of its own; the digits its base has not are greyed out.
Grid {
    id: keypad

    required property Calculator calculator
    // The window, whose flashed() lights up a key pressed on the keyboard.
    required property var window
    property bool scientific: false
    property bool programmer: false
    property real keyWidth: 46
    property real keyHeight: 46

    // Each key: `name` (what engine.js calls it, or the window's "clearKey"),
    // `label` (rich text where `rich`), `kind`, `symbol`, and `alt`, the key it is while
    // 2nd is on.
    readonly property var basicRows: [
        [{ name: "back", symbol: "delete", kind: Key.Function },
         { name: "clearKey", kind: Key.Function },
         { name: "%", label: "%", kind: Key.Function },
         { name: "÷", label: "÷", kind: Key.Operator }],
        [digit("7"), digit("8"), digit("9"), { name: "×", label: "×", kind: Key.Operator }],
        [digit("4"), digit("5"), digit("6"), { name: "−", label: "−", kind: Key.Operator }],
        [digit("1"), digit("2"), digit("3"), { name: "+", label: "+", kind: Key.Operator }],
        [{ name: "negate", label: "<sup>+</sup>/<sub>−</sub>", kind: Key.Digit, rich: true },
         digit("0"),
         { name: ".", label: Qt.locale().decimalPoint, kind: Key.Digit },
         { name: "=", label: "=", kind: Key.Operator }]
    ]
    readonly property var scientificRows: [
        [fn("(", "("), fn(")", ")"), fn("mc", "mc"), fn("m+", "m+"), fn("m-", "m−"), fn("mr", "mr")],
        [fn("second", "2nd"), fn("square", "x<sup>2</sup>"), fn("cube", "x<sup>3</sup>"),
         fn("power", "x<sup>y</sup>"), fn("exp", "e<sup>x</sup>", fn("ypower", "y<sup>x</sup>")),
         fn("tenPower", "10<sup>x</sup>", fn("twoPower", "2<sup>x</sup>"))],
        [fn("reciprocal", "<sup>1</sup>/x"), fn("sqrt", "<sup>2</sup>√x"), fn("cbrt", "<sup>3</sup>√x"),
         fn("root", "<sup>y</sup>√x"), fn("ln", "ln", fn("logy", "log<sub>y</sub>")),
         fn("log10", "log<sub>10</sub>", fn("log2", "log<sub>2</sub>"))],
        [fn("factorial", "x!"), fn("sin", "sin", fn("asin", "sin<sup>−1</sup>")),
         fn("cos", "cos", fn("acos", "cos<sup>−1</sup>")), fn("tan", "tan", fn("atan", "tan<sup>−1</sup>")),
         fn("e", "e"), fn("EE", "EE")],
        [fn("angle", "Rad"), fn("sinh", "sinh", fn("asinh", "sinh<sup>−1</sup>")),
         fn("cosh", "cosh", fn("acosh", "cosh<sup>−1</sup>")), fn("tanh", "tanh", fn("atanh", "tanh<sup>−1</sup>")),
         fn("pi", "π"), fn("rand", "Rand")]
    ]

    // Programmer's seven columns: the bitwise keys at the left, the hexadecimal digits
    // over the decimal ones, the operators at the right. Its clear key is C, or AC when
    // there is nothing to clear, and ⌫ is a key of its own.
    readonly property var programmerRows: [
        [{ name: "back", symbol: "delete", kind: Key.Scientific }, fn("(", "("), fn(")", ")"),
         digit("D"), digit("E"), digit("F"), { name: "clearKey", kind: Key.Function }],
        [fn("AND", "AND"), fn("OR", "OR"), fn("XOR", "XOR"), digit("A"), digit("B"), digit("C"),
         { name: "÷", label: "÷", kind: Key.Operator }],
        [fn("NOR", "NOR"), fn("shiftLeft", "&lt;&lt;"), fn("shiftRight", "&gt;&gt;"), digit("7"), digit("8"), digit("9"),
         { name: "×", label: "×", kind: Key.Operator }],
        [fn("NOT", "NOT"), fn("shiftLeftY", "X&lt;&lt;Y"), fn("shiftRightY", "X&gt;&gt;Y"), digit("4"), digit("5"), digit("6"),
         { name: "−", label: "−", kind: Key.Operator }],
        [fn("NEG", "NEG"), fn("RoL", "RoL"), fn("RoR", "RoR"), digit("1"), digit("2"), digit("3"),
         { name: "+", label: "+", kind: Key.Operator }],
        [fn("mod", "mod"), fn("flip8", "flip<sub>8</sub>"), fn("flip16", "flip<sub>16</sub>"), digit("FF"), digit("0"), digit("00"),
         { name: "=", label: "=", kind: Key.Operator }]
    ]

    function digit(d) {
        return { name: d, label: d, kind: Key.Digit };
    }
    function fn(name, label, alt) {
        return { name: name, label: label, kind: Key.Scientific, rich: true, alt: alt };
    }
    // Whether a key types digits the base has not (8 and 9 in octal, A to F in decimal).
    function outOfBase(name) {
        if (!programmer || !/^([0-9A-F]|00|FF)$/.test(name)) {
            return false;
        }
        const digits = "0123456789ABCDEF";
        return digits.indexOf(name[0]) >= calculator.base;
    }

    columns: programmer ? 7 : scientific ? 10 : 4

    Repeater {
        model: {
            if (keypad.programmer) {
                return [].concat(...keypad.programmerRows);
            }
            const keys = [];
            for (let row = 0; row < keypad.basicRows.length; ++row) {
                if (keypad.scientific) {
                    keys.push(...keypad.scientificRows[row]);
                }
                keys.push(...keypad.basicRows[row]);
            }
            return keys;
        }

        Key {
            id: key

            required property var modelData
            // The key as it is now: its 2nd function while 2nd is on.
            readonly property var entry: keypad.calculator.second && modelData.alt ? modelData.alt : modelData
            readonly property bool isClear: entry.name === "clearKey"
            // What engine.js is told when it is clicked: C clears what is typed, then
            // everything.
            readonly property string name: isClear ? "escape" : entry.name

            width: keypad.keyWidth
            height: keypad.keyHeight
            kind: entry.kind
            rich: entry.rich === true
            enabled: !keypad.outOfBase(entry.name)
            text: isClear ? (keypad.calculator.canDelete ? "C" : "AC")
                : entry.name === "angle" ? (keypad.calculator.radians ? "Deg" : "Rad")
                : (entry.label || "")
            symbol: entry.symbol || ""
            selected: (entry.name !== "" && entry.name === keypad.calculator.pendingOperator)
                      || (entry.name === "second" && keypad.calculator.second)

            onClicked: keypad.calculator.press(name)

            Connections {
                target: keypad.window
                function onFlashed(pressed) {
                    if (pressed === key.entry.name
                            || (key.isClear && (pressed === "clear" || pressed === "escape"))) {
                        key.flash();
                    }
                }
            }
        }
    }
}

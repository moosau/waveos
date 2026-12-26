import QtQuick
import "engine.js" as Engine
import "programmer.js" as Programmer

// The calculator the window shows: engine.js's state, what the display and keys show of
// it, and the calculations made, newest first. In Programmer mode it is programmer.js's
// state instead, whole numbers of 64 bits; switching mode carries the number shown across
// (into Programmer, its whole part).
QtObject {
    id: calculator

    property var state: Engine.initial()
    property var programmerState: Programmer.initial()
    property bool programmer: false

    readonly property string display: programmer ? Programmer.displayText(programmerState) : Engine.displayText(state)
    readonly property string expression: programmer ? Programmer.expressionText(programmerState) : Engine.expressionText(state)
    readonly property bool error: programmer ? programmerState.error : Engine.isError(state)
    // The clear key: ⌫ while there is something to take back, AC otherwise.
    readonly property bool canDelete: programmer ? Programmer.canDelete(programmerState) : Engine.canDelete(state)
    // The operator held down on the keypad, or "".
    readonly property string pendingOperator: programmer ? Programmer.pendingOperator(programmerState)
                                                         : Engine.pendingOperator(state)
    readonly property bool radians: state.radians
    readonly property bool second: state.second
    readonly property bool hasMemory: state.hasMemory
    // Programmer's base (8, 10 or 16), and the 64 bits of its number, the highest first.
    readonly property int base: programmerState.base
    readonly property string bits: Programmer.bitsText(programmerState)
    // The number shown, as a number (Convert mode converts it); NaN for an error.
    readonly property real value: {
        if (programmer) {
            return error ? NaN : Programmer.toNumber(Programmer.value(programmerState), true);
        }
        const text = Engine.copyText(state);
        return text === "" ? NaN : Number(text.replace(Qt.locale().decimalPoint, "."));
    }
    // Each: `expression`, `result` (as shown), `value`, and `bits`, Programmer's result
    // as 16 hexadecimal digits ("" for the other modes').
    readonly property ListModel history: ListModel {}

    // The number shown goes across as a number shown, not one typed: a digit starts anew.
    onProgrammerChanged: {
        if (programmer) {
            const next = Programmer.initial(programmerState);
            if (!Engine.isError(state)) {
                next.current = Programmer.shown(Programmer.fromNumber(Engine.value(state)));
            }
            programmerState = next;
        } else {
            const next = Engine.initial(state);
            if (!programmerState.error) {
                next.current = Engine.shown(Engine.round(Programmer.toNumber(Programmer.value(programmerState), true)));
            }
            state = next;
        }
    }

    // A key by its name in engine.js, or programmer.js in Programmer mode.
    function press(key) {
        if (programmer) {
            programmerState = Programmer.press(programmerState, key);
            const made = programmerState.evaluated;
            if (made) {
                history.insert(0, {
                    expression: made.expression,
                    result: Programmer.format(made.value, programmerState.base),
                    value: Programmer.toNumber(made.value, true),
                    bits: Programmer.hex(made.value)
                });
            }
            return;
        }
        state = Engine.press(state, key);
        const done = state.evaluated;
        if (done) {
            history.insert(0, {
                expression: done.expression,
                result: Engine.formatValue(done.value),
                value: done.value,
                bits: ""
            });
        }
    }

    // The number shown, as copying takes it.
    function copyText() {
        return programmer ? Programmer.copyText(programmerState) : Engine.copyText(state);
    }

    // A number pasted in; text that is not one is passed over.
    function paste(text) {
        if (programmer) {
            programmerState = Programmer.paste(programmerState, text);
        } else {
            state = Engine.paste(state, text);
        }
    }

    // A number written as the display writes one.
    function format(v) {
        return Engine.formatValue(v);
    }

    // A result from the history, as the operand: Programmer's exactly, from its bits.
    function recall(value, bits) {
        if (programmer) {
            programmerState = Programmer.recall(programmerState,
                bits ? Programmer.fromText(bits, 16) : Programmer.fromNumber(value));
        } else {
            state = Engine.recall(state, value);
        }
    }

    function setBase(base) {
        programmerState = Programmer.setBase(programmerState, base);
    }

    // Bit `i` (0 the lowest) of Programmer's number, turned over.
    function toggleBit(i) {
        programmerState = Programmer.toggleBit(programmerState, i);
    }

    // The character Programmer's number is the code of, in ASCII or Unicode, or "".
    function character(unicode) {
        return Programmer.character(programmerState, unicode);
    }

    // Numbers are written with the locale's point and the mark between thousands.
    Component.onCompleted: {
        const locale = Qt.locale();
        Engine.setLocale(locale.decimalPoint, locale.groupSeparator);
        Programmer.setLocale(locale.groupSeparator);
        state = Engine.initial();
        programmerState = Programmer.initial(programmerState);
    }
}

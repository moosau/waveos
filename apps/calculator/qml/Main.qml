pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSCalculator

// The Calculator window: one sheet of Liquid Wave with no title bar, the
// window buttons over the display, the number at the top right and the round keys under
// it. Basic is the four columns of keys; Scientific puts six columns of functions to
// their left. The mode button, at the top right, has the keypads' menu. The history,
// when shown, is at the side. Convert (^⌥C) puts a number's
// conversion to another unit under it (ConvertDisplay). Programmer is seven columns of
// keys for whole numbers of 64 bits under a display of its own (ProgrammerDisplay);
// Convert is not for it.
//
// The window draws itself, glass, shadow and all; it is as large as the glass and the
// room its shadow needs round it, and clicks there go through to what is under it.
Window {
    id: window

    // The keypads.
    enum Mode {
        Basic,
        Scientific,
        Programmer
    }

    readonly property bool scientific: prefs.mode === Main.Scientific
    readonly property bool programmer: prefs.mode === Main.Programmer
    readonly property bool historyShown: prefs.historyShown
    readonly property bool converting: prefs.converting && !programmer

    // Measured from the design (at 2x): the Basic window is 230 by 407.5 points,
    // its keys 48 across and 6 apart, 10 in from the glass's edge and from 133 down.
    // Scientific is taken to have the same (it was not measured). Programmer's keys are as
    // wide as Scientific's and shorter, its window about 455 by 540.
    readonly property real keyHeight: programmer ? 42 : 48
    // The scientific keys are capsules, a little wider than they are tall.
    readonly property real keyWidth: scientific || programmer ? 54 : 48
    readonly property real keyGap: programmer ? 9 : 6
    // Between the keys and the glass's edge.
    readonly property real inset: programmer ? 12 : 10
    // From the top of the glass to the top of the keys: the window buttons and the display.
    // Convert's two numbers take 52 more, as the design shows (keys 105 lower at 2x).
    // Programmer's display has its buttons under the number, and the bits under those.
    readonly property real displayHeight: programmer ? (prefs.binaryShown ? 236 : 168) : converting ? 185 : 133
    readonly property real historyWidth: 220
    readonly property int columns: programmer ? 7 : scientific ? 10 : 4
    readonly property int rows: programmer ? 6 : 5

    readonly property real panelWidth: 2 * inset + columns * keyWidth + (columns - 1) * keyGap
    readonly property real panelHeight: displayHeight + rows * keyHeight + (rows - 1) * keyGap + inset

    readonly property Palette colors: Tokens.colors

    // A key pressed on the keyboard: done, and its key on the keypad lights up.
    signal flashed(string name)

    function press(name) {
        calculator.press(name);
        window.flashed(name);
    }

    // The key on the keypad a key of the keyboard is, or "".
    function keyFor(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) {
            return "";
        }
        switch (event.key) {
        case Qt.Key_Return:
        case Qt.Key_Enter:
            return "=";
        case Qt.Key_Escape:
            return "escape";
        case Qt.Key_Backspace:
        case Qt.Key_Delete:
            return "back";
        }
        const text = event.text;
        if (/^[0-9]$/.test(text)) {
            return text;
        }
        if (text === "." || text === Qt.locale().decimalPoint) {
            return ".";
        }
        if (window.programmer) {
            // The hexadecimal digits, and the operators C writes so.
            if (/^[a-fA-F]$/.test(text)) {
                return text.toUpperCase();
            }
            const coded = {
                "+": "+", "-": "−", "*": "×", "x": "×", "X": "×", "/": "÷", "=": "=", "%": "mod",
                "(": "(", ")": ")", "&": "AND", "|": "OR", "^": "XOR", "~": "NOT",
                "<": "shiftLeft", ">": "shiftRight"
            };
            return coded[text] || "";
        }
        const typed = {
            "+": "+", "-": "−", "*": "×", "x": "×", "X": "×", "/": "÷", "=": "=", "%": "%",
            "^": "power", "(": "(", ")": ")", "!": "factorial"
        };
        return typed[text] || "";
    }

    function setMode(mode) {
        prefs.mode = mode;
    }
    function toggleConvert() {
        if (!programmer) {
            prefs.converting = !prefs.converting;
        }
    }
    // The number shown, to the clipboard; a number on the clipboard, typed in.
    function copy() {
        const text = calculator.copyText();
        if (text !== "") {
            Clipboard.text = text;
        }
    }
    function paste() {
        calculator.paste(Clipboard.text);
    }

    // One size for each keypad: the window cannot be resized.
    readonly property real fullWidth: glass.width + 2 * glass.reach
    readonly property real fullHeight: glass.height + 2 * glass.reach

    width: fullWidth
    height: fullHeight
    minimumWidth: fullWidth
    maximumWidth: fullWidth
    minimumHeight: fullHeight
    maximumHeight: fullHeight
    visible: true
    title: "Calculator"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs

        property int mode: Main.Basic
        property bool historyShown: false
        // Convert: on or off, the kind of unit (units.js), each field's unit, and which of
        // the two the keys type into. Minutes to years at first, as the design shows.
        property bool converting: false
        property int convertKind: 10
        property int convertTop: 2
        property int convertBottom: 7
        property int convertActive: 0
        // Programmer: its base, whether the bits are shown, and whether the character
        // shown is the number's in Unicode rather than ASCII.
        property int base: 10
        property bool binaryShown: true
        property bool unicode: false
    }

    Calculator {
        id: calculator

        programmer: window.programmer
        Component.onCompleted: setBase(prefs.base)
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    // The menus in the menu bar along the top of the screen; Copy, Paste and the keypads'
    // keys (⌃1, ⌃2, ⌃3) are theirs.
    AppMenuBar {
        host: window
        calculator: calculator
        prefs: prefs
    }
    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: window.close()
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }

    // Where nothing blurs what is behind (no window manager effects), the glass's own fill
    // would let the desktop show through: the window is solid there instead.
    Rectangle {
        anchors.fill: glass
        radius: glass.radius
        visible: !glass.blurred
        color: window.colors.windowBackground
    }

    LiquidWave {
        id: glass

        x: reach
        y: reach
        width: (window.historyShown ? window.historyWidth : 0) + window.panelWidth
        height: window.panelHeight
        size: LiquidWave.Large
        radius: Tokens.windowRadius
        shadows: Tokens.windowShadow
        maskInput: true
    }

    Item {
        id: content

        anchors.fill: glass
        focus: true

        Keys.onPressed: event => {
            const name = window.keyFor(event);
            if (name !== "") {
                window.press(name);
                event.accepted = true;
            }
        }

        History {
            id: history

            // Under the window buttons.
            x: window.inset
            y: 48
            width: window.historyWidth - 2 * window.inset
            height: parent.height - y - window.inset
            visible: window.historyShown
            calculator: calculator
            onChosen: (value, bits) => calculator.recall(value, bits)
        }

        // Between the history and the keypad.
        Rectangle {
            x: window.historyWidth
            y: window.inset
            width: 1
            height: parent.height - 2 * window.inset
            visible: window.historyShown
            color: window.colors.separatorVibrant
        }

        Item {
            id: panel

            x: window.historyShown ? window.historyWidth : 0
            width: window.panelWidth
            height: parent.height

            ConvertDisplay {
                visible: window.converting
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: window.inset + 4
                anchors.rightMargin: window.inset + 4
                height: window.displayHeight - 8
                calculator: calculator
                prefs: prefs
                rates: ExchangeRates.rates
            }

            Display {
                visible: !window.converting && !window.programmer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: window.inset + 4
                anchors.rightMargin: window.inset + 4
                height: window.displayHeight - 8
                calculator: calculator
                scientific: window.scientific
            }

            // Flush with the keys, as the design shows it.
            ProgrammerDisplay {
                visible: window.programmer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: window.inset
                anchors.rightMargin: window.inset
                height: window.displayHeight - 8
                calculator: calculator
                prefs: prefs
            }

            Keypad {
                x: window.inset
                y: window.displayHeight
                columns: window.columns
                keyWidth: window.keyWidth
                keyHeight: window.keyHeight
                spacing: window.keyGap
                scientific: window.scientific
                programmer: window.programmer
                calculator: calculator
                window: window
            }

            // The mode button, at the top right: 36 across, centred 26 from the top and the
            // right, with the calculator symbol.
            T.AbstractButton {
                id: modeButton

                x: parent.width - 26 - width / 2
                y: WindowMetrics.toolbarCenter - height / 2
                width: 36
                height: 36
                focusPolicy: Qt.NoFocus
                onClicked: modeMenu.popup(modeButton, -4, modeButton.height + 4)

                background: Rectangle {
                    radius: width / 2
                    color: Qt.rgba(window.colors.controlFill.r, window.colors.controlFill.g, window.colors.controlFill.b,
                                   (Tokens.dark ? 0.18 : 0.08) + (modeButton.down || modeMenu.visible ? 0.12 : 0))
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, Tokens.dark ? 0.14 : 0.3)
                }
                contentItem: Item {
                    Symbol {
                        anchors.centerIn: parent
                        kind: "calculator"
                        size: 21
                        color: window.colors.labelsVibrantPrimary
                    }
                }
            }
        }

        // The window buttons, their first centred 26 from the glass's left and top, and the
        // button that shows the history, centred 124 along, over the display.
        Item {
            WindowControls {
                x: WindowMetrics.controlsInset
                y: WindowMetrics.toolbarCenter - height / 2
                zoomable: false
            }

            SidebarToggle {
                x: 124 - width / 2
                y: WindowMetrics.toolbarCenter - height / 2
                shown: window.historyShown
                showLabel: "Show History"
                hideLabel: "Hide History"
                shortcutText: "⌃⇧H"
                onToggleRequested: prefs.historyShown = !prefs.historyShown
            }
        }
    }

    // The mode button's menu: the keypads and Convert. (RPN Mode and Math Notes have nothing
    // behind them here; the history has its own button.) A window of its own: the
    // calculator's is too small to hold it.
    Menu {
        id: modeMenu
        popupType: T.Popup.Window

        MenuItem {
            text: "Basic"
            checkable: true
            checked: !window.scientific && !window.programmer
            onTriggered: {
                window.setMode(Main.Basic);
                checked = Qt.binding(() => !window.scientific && !window.programmer);
            }
        }
        MenuItem {
            text: "Scientific"
            checkable: true
            checked: window.scientific
            onTriggered: {
                window.setMode(Main.Scientific);
                checked = Qt.binding(() => window.scientific);
            }
        }
        MenuItem {
            text: "Programmer"
            checkable: true
            checked: window.programmer
            onTriggered: {
                window.setMode(Main.Programmer);
                checked = Qt.binding(() => window.programmer);
            }
        }
        MenuSeparator {}
        MenuItem {
            text: "Convert"
            checkable: true
            enabled: !window.programmer
            checked: window.converting
            onTriggered: {
                window.toggleConvert();
                checked = Qt.binding(() => window.converting);
            }
        }
    }
}

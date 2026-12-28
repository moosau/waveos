pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell

Repeater {
    id: buttons
    required property var controller
    required property real fieldLeft

    function place(showButtons, animated) {
        for (let i = 0; i < buttons.count; i++) {
            const button = buttons.itemAt(i);
            if (button) {
                button.go(showButtons, animated);
            }
        }
    }

    model: buttons.controller.modes

    Item {
        id: button
        required property int index
        required property var modelData
        // 0 under the field's end, 1 in its place.
        property real out: 0
        readonly property real hiddenX: buttons.fieldLeft + Look.searchShortWidth - width
        readonly property real placeX: buttons.fieldLeft + Look.searchShortWidth + Look.searchButtonGap + index * (Look.searchButtonSize + Look.searchButtonGap)
        readonly property bool chosen: buttons.controller.mode === modelData.key

        function go(shown, animated) {
            coming.stop();
            going.stop();
            if (!animated) {
                out = shown ? 1 : 0;
            } else if (shown) {
                coming.restart();
            } else {
                going.restart();
            }
        }

        x: hiddenX + (placeX - hiddenX) * out
        width: Look.searchButtonSize
        height: width
        opacity: Math.max(0, Math.min(1, out * 4))
        // A slight settle to full size: never larger than 1, never bouncing.
        scale: 0.92 + 0.08 * Math.max(0, Math.min(1, out))
        visible: opacity > 0 && !buttons.controller.apps

        SequentialAnimation {
            id: coming
            PauseAnimation {
                duration: Look.searchButtonsDelay + button.index * Look.searchButtonsStagger
            }
            NumberAnimation {
                target: button
                property: "out"
                to: 1
                duration: D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
        NumberAnimation {
            id: going
            target: button
            property: "out"
            to: 0
            duration: D.Motion.instant
            easing.type: D.Motion.outCubic
        }

        SearchGlass {
            anchors.fill: parent
            radius: width / 2
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: button.chosen ? D.Tokens.colors.accent : Look.searchQuiet
            visible: (button.chosen || buttonPointer.hovered) && !buttons.controller.leaving
        }
        // The symbol of the mode (shared/symbols); the Store's "A" of
        // Applications is drawn here.
        SearchGlyph {
            visible: button.modelData.key === "apps" && !buttons.controller.leaving
            anchors.centerIn: parent
            size: Look.searchButtonGlyph
            path: buttons.controller.modes[0].glyph
            ink: button.chosen ? D.Tokens.colors.labelsWhite : Look.searchDim
        }
        D.SymbolIcon {
            visible: button.modelData.key !== "apps" && !buttons.controller.leaving
            anchors.centerIn: parent
            size: Look.searchButtonGlyph
            source: "qrc:/symbols/" + button.modelData.key + ".svg"
            color: button.chosen ? D.Tokens.colors.labelsWhite : Look.searchDim
        }
        HoverHandler {
            id: buttonPointer
            onHoveredChanged: {
                if (hovered) {
                    buttons.controller.hint = button.modelData.key;
                } else if (buttons.controller.hint === button.modelData.key) {
                    buttons.controller.hint = "";
                }
            }
        }
        TapHandler {
            onTapped: buttons.controller.choose(button.modelData.key)
        }
    }
}

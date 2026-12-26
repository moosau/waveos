import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// The find bar under the ruler (Edit ▸ Find ▸ Find…, ⌘F): what to look for, how many
// times it is there, the previous and next one, and Done. Return finds the next,
// Shift-Return the previous, Escape closes it.
Rectangle {
    id: bar

    property alias text: field.text
    property int matches: 0
    property bool dark: Tokens.dark

    signal next()
    signal previous()
    signal done()

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    function focusField() {
        field.forceActiveFocus();
        field.selectAll();
    }

    implicitHeight: Look.findBarHeight
    color: colors.windowBackground

    Rectangle {
        anchors.fill: parent
        color: bar.colors.controlFill
        opacity: 0.03
    }

    SearchField {
        id: field

        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.right: found.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        controlSize: Design.Small
        dark: bar.dark
        placeholderText: "Find"
        Keys.onReturnPressed: (event) => (event.modifiers & Qt.ShiftModifier) ? bar.previous() : bar.next()
        Keys.onEnterPressed: bar.next()
        Keys.onEscapePressed: bar.done()
    }

    Text {
        id: found

        anchors.right: buttons.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: field.text === "" ? "" : bar.matches === 0 ? "Not found" : bar.matches === 1 ? "1 found" : bar.matches + " found"
        color: bar.colors.labelsSecondary
        font.pixelSize: 11
    }

    Row {
        id: buttons

        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        SegmentedControl {
            anchors.verticalCenter: parent.verticalCenter
            width: 48
            controlSize: Design.Small
            focusPolicy: Qt.NoFocus
            dark: bar.dark
            enabled: bar.matches > 0
            model: ["‹", "›"]
            currentIndex: -1
            onActivated: (index) => {
                currentIndex = -1;
                if (index === 0)
                    bar.previous();
                else
                    bar.next();
            }
        }
        PushButton {
            anchors.verticalCenter: parent.verticalCenter
            controlSize: Design.Small
            focusPolicy: Qt.NoFocus
            dark: bar.dark
            text: "Done"
            onClicked: bar.done()
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: bar.colors.labelsQuaternary
    }
}

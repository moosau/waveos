pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The history, at the side of the keypad: the calculations made since the calculator was
// opened, newest first, each its expression in grey over its result. Clicking one puts its
// result where the number being typed goes.
Item {
    id: history

    required property Calculator calculator
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    // `bits`: a Programmer result's 64 bits in hexadecimal, so it comes back exactly.
    signal chosen(real value, string bits)

    Text {
        anchors.centerIn: list
        visible: list.count === 0
        text: "No History"
        font: Tokens.bodyRegular
        color: history.colors.labelsVibrantSecondary
    }

    ListView {
        id: list

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: clear.top
        anchors.bottomMargin: 8
        clip: true
        spacing: 2
        model: history.calculator.history
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        delegate: T.ItemDelegate {
            id: row

            required property string expression
            required property string result
            required property real value
            required property string bits

            width: ListView.view.width
            implicitHeight: implicitContentHeight + topPadding + bottomPadding
            padding: 8
            focusPolicy: Qt.NoFocus
            onClicked: history.chosen(row.value, row.bits)

            background: Rectangle {
                radius: 8
                color: history.colors.controlFill
                opacity: row.down ? 0.12 : row.hovered ? 0.06 : 0
            }
            contentItem: Column {
                spacing: 2

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: row.expression
                    font: Tokens.subheadlineRegular
                    color: history.colors.labelsVibrantSecondary
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: row.result
                    font: Tokens.title2Regular
                    color: history.colors.labelsVibrantPrimary
                }
            }
        }
    }

    PushButton {
        id: clear

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        controlSize: Design.Small
        dark: history.dark
        text: "Clear"
        enabled: list.count > 0
        focusPolicy: Qt.NoFocus
        onClicked: history.calculator.history.clear()
    }
}

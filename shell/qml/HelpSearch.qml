import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The first row of an app's Help menu, as on WaveOS: "Search" and a search field that finds
// the app's menu entries by their names. The menu bar fills in what it finds under it
// (MenuBar.searchHelp); the field only says what has been typed.
Item {
    id: row

    property alias text: field.text
    // Typed into, or emptied.
    signal searched(string text)
    // Return pressed: the first entry found is to be chosen.
    signal accepted()

    function focusField() {
        field.forceActiveFocus();
    }

    implicitWidth: Look.helpSearchWidth
    implicitHeight: Look.helpSearchHeight

    Text {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: "Search"
        font.pixelSize: D.Tokens.metrics(D.Design.Medium).menuFontSize
        color: D.Tokens.colors.labelsPrimary
    }
    D.SearchField {
        id: field
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: label.right
        anchors.leftMargin: Look.helpSearchGap
        anchors.right: parent.right
        anchors.rightMargin: Look.menuNameEnd - D.Tokens.menuLooks.padding[1]
        controlSize: D.Design.Small
        onTextChanged: row.searched(text)
        onAccepted: row.accepted()
        Keys.onEscapePressed: event => event.accepted = false
    }
}

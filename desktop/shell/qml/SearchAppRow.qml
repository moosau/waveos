import QtQuick
import WaveOS.Design as D
import WaveOSShell

// An app as a row, in the Applications view's list.
Item {
    id: row
    required property var host
    required property int index
    required property var modelData
    property bool marked: false
    readonly property bool bright: marked && row.host.picked

    width: ListView.view ? ListView.view.width : 0
    height: Look.searchRowHeight

    SearchRowMark {
        visible: row.marked
        bright: row.bright
    }
    AppIcon {
        x: Look.searchRowIconLeft
        anchors.verticalCenter: parent.verticalCenter
        width: Look.searchRowIcon
        height: width
        name: row.modelData.icon
    }
    Text {
        anchors {
            left: parent.left
            leftMargin: Look.searchRowTextLeft
            right: parent.right
            rightMargin: Look.searchInset
            verticalCenter: parent.verticalCenter
        }
        elide: Text.ElideRight
        text: row.modelData.name
        textFormat: Text.PlainText
        color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchRowTextSize
        font.weight: Look.searchTextWeight
        font.letterSpacing: D.Tokens.textSpacing(Look.searchRowTextSize)
    }
    HoverHandler {
        onPointChanged: if (hovered) row.host.pointed(row.index, point.scenePosition)
    }
    TapHandler {
        onTapped: {
            row.host.launchApp(row.modelData);
        }
    }
}

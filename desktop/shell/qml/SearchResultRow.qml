import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A thing found, as a row: its picture, its name, and quietly at its end where it is
// (a file's folder) or when it was copied; on the marked row instead what Return
// does, with its keycap.
Item {

    // A keycap with a word on it ("return").
    component Keycap: D.SquircleRect {
        property alias text: word.text
        property bool bright: false
        width: word.implicitWidth + 2 * Look.searchHitKeyPadding
        height: Look.searchHitKeyHeight
        radius: Look.searchHitKeyRadius
        color: bright ? Qt.rgba(1, 1, 1, 0.25) : Look.searchHitKeyFill
        Text {
            id: word
            anchors.centerIn: parent
            color: parent.bright ? D.Tokens.colors.labelsWhite : Look.searchKeyText
            font.pixelSize: Look.searchHitKeyTextSize
        }
    }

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
    SearchPicture {
        host: row.host
        x: Look.searchRowIconLeft
        anchors.verticalCenter: parent.verticalCenter
        width: Look.searchRowIcon
        height: width
        sort: row.modelData.sort
        icon: row.modelData.icon
        preview: row.modelData.preview
        tint: row.modelData.sort === "pane" ? (row.modelData.data.color || "") : ""
        symbol: row.modelData.symbol || ""
        app: row.modelData.sort === "copy" ? (row.modelData.data.app || "") : ""
    }
    Row {
        id: end
        anchors {
            right: parent.right
            rightMargin: Look.searchRowIconLeft
            verticalCenter: parent.verticalCenter
        }
        spacing: Look.searchHitGap

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !row.marked && text.length > 0
            width: Math.min(implicitWidth, row.width * 0.38)
            elide: Text.ElideMiddle
            text: row.modelData.detail
            textFormat: Text.PlainText
            color: Look.searchDim
            font.pixelSize: Look.searchRowKindSize
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.marked
            text: row.modelData.sort === "copy" || row.modelData.sort === "calc" ? "Copy" : row.modelData.sort === "window" ? "Show" : row.modelData.sort === "action" ? "Run" : row.modelData.sort === "file" && row.modelData.data.isDir ? "Open Folder" : "Open"
            color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
            font.pixelSize: Look.searchHitTextSize
        }
        Keycap {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.marked
            bright: row.bright
            text: "return"
        }
    }
    Text {
        id: titleText
        anchors {
            left: parent.left
            leftMargin: Look.searchRowTextLeft
            right: end.left
            rightMargin: Look.searchInset
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: row.modelData.snippet ? -9 : 0
        }
        elide: Text.ElideRight
        text: row.modelData.title
        textFormat: Text.PlainText
        color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchRowTextSize
        font.weight: Look.searchTextWeight
        font.letterSpacing: D.Tokens.textSpacing(Look.searchRowTextSize)
    }
    // A file found by what it says: the line of it that has the words, under its name.
    Text {
        anchors {
            left: parent.left
            leftMargin: Look.searchRowTextLeft
            right: end.left
            rightMargin: Look.searchInset
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: 10
        }
        visible: text.length > 0
        elide: Text.ElideRight
        text: row.modelData.snippet || ""
        textFormat: Text.PlainText
        color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
        font.pixelSize: Look.searchSnippetSize
    }
    HoverHandler {
        onPointChanged: if (hovered) row.host.pointed(row.index, point.scenePosition)
    }
    TapHandler {
        onTapped: row.host.act(row.index, false)
    }
}

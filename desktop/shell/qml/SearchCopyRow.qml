import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A copy in Clipboard: a page, its first line, "Text · Copied 9:59 AM", and a round
// button that puts it back on the clipboard.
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
    SearchCopyPicture {
        host: row.host
        x: Look.searchPageLeft + (Look.searchPageWidth - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        picture: row.modelData.picture || ""
        app: row.modelData.app || ""
    }
    Text {
        id: copyTitle
        anchors {
            left: parent.left
            leftMargin: Look.searchRowTextLeft
            right: copyButton.left
            rightMargin: Look.searchInset
            baseline: parent.top
            baselineOffset: Look.searchCopyTitleBaseline
        }
        elide: Text.ElideRight
        text: row.host.copyTitle(row.modelData)
        textFormat: Text.PlainText
        color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchCopyTitleSize
    }
    Text {
        anchors {
            left: copyTitle.left
            right: copyTitle.right
            baseline: parent.top
            baselineOffset: Look.searchCopyNoteBaseline
        }
        elide: Text.ElideRight
        text: (row.modelData.picture ? row.modelData.kind : "Text") + " · " + row.host.copiedAt(row.modelData.time)
        color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
        font.pixelSize: Look.searchCopyNoteSize
    }
    Item {
        id: copyButton
        x: parent.width - Look.searchCopyButtonInset - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Look.searchCopyButton
        height: width

        // A filled disc with a solid sign, as the design's.
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: row.bright ? Qt.rgba(1, 1, 1, 0.25) : Look.searchCopyButtonFill
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Look.searchQuiet
            visible: copyPointer.hovered
        }
        D.SymbolIcon {
            anchors.centerIn: parent
            size: Look.searchCopyButtonGlyph
            source: "qrc:/symbols/clipboard.svg"
            color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchCopyButtonInk
        }
        HoverHandler {
            id: copyPointer
        }
        TapHandler {
            onTapped: row.host.act(row.index, false)
        }
    }
    HoverHandler {
        onPointChanged: if (hovered) row.host.pointed(row.index, point.scenePosition)
    }
    TapHandler {
        onTapped: row.host.act(row.index, false)
    }
}

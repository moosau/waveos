import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A file in Files' grid: its picture on a square that is shaded when marked, and
// its name in up to two lines under it.
Item {
    id: cell
    required property var host
    // Its place in what is listed (Suggestions, then Recents).
    property int place: 0
    property var file
    property bool marked: false
    readonly property bool bright: marked && cell.host.picked

    width: Look.searchFileCellWidth
    height: Look.searchFileCellHeight

    D.SquircleRect {
        x: (parent.width - width) / 2
        y: Look.searchFileMarkTop
        width: Look.searchFileMark
        height: width
        radius: Look.searchFileMarkRadius
        visible: cell.marked || filePointer.hovered
        color: cell.bright ? D.Tokens.colors.accent : Look.searchQuiet
    }
    SearchFilePicture {
        host: cell.host
        x: (parent.width - width) / 2
        y: Look.searchFileMarkTop + (Look.searchFileMark - height) / 2
        width: Look.searchFileIcon
        height: width
        icon: cell.file.icon
        preview: cell.file.preview
        opener: cell.file.opener || ""
    }
    Text {
        x: 4
        y: Look.searchFileNameTop
        width: parent.width - 8
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        maximumLineCount: 2
        elide: Text.ElideRight
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.searchFileNameLine
        text: cell.file.name
        textFormat: Text.PlainText
        color: D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchFileNameSize
    }
    HoverHandler {
        id: filePointer
        onPointChanged: if (hovered) cell.host.pointed(cell.place, point.scenePosition)
    }
    TapHandler {
        onTapped: cell.host.act(cell.place, false)
        onDoubleTapped: cell.host.act(cell.place, false)
    }
}

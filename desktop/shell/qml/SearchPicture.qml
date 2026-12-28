import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The picture of anything listed, in a square of its size: an app's icon, a file's
// picture, or a page for a copy.
Item {
    id: picture
    required property var host
    property string sort
    property string icon
    property string preview
    // A pane's colour, by its name in the design's palette.
    property string tint: ""
    // An action's sign (shared/symbols).
    property string symbol: ""
    // The app a copy was copied in.
    property string app: ""

    AppIcon {
        anchors.fill: parent
        visible: picture.sort === "app" || picture.sort === "calc" || picture.sort === "window"
                 || (picture.sort === "action" && picture.icon.length > 0)
        name: visible ? picture.icon : ""
    }
    // A pane of Settings, or an action of WaveOS's own: its sign in white on a tile of
    // its colour (grey for an action), as Settings' sidebar has it.
    D.SquircleRect {
        anchors.fill: parent
        anchors.margins: parent.width * 0.06
        visible: picture.sort === "pane" || (picture.sort === "action" && picture.icon.length === 0)
        radius: width * 0.23
        color: visible && picture.tint.length > 0 && D.Tokens.colors[picture.tint] !== undefined ? D.Tokens.colors[picture.tint] : D.Tokens.colors.graysGray
        D.SymbolIcon {
            anchors.centerIn: parent
            size: parent.width * 0.62
            color: "white"
            source: !parent.visible ? "" : picture.sort === "action" ? "qrc:/symbols/" + picture.symbol + ".svg"
                // A pane's own symbol (Settings names it by its URL), or the icon theme's.
                : picture.icon.indexOf(":") >= 0 ? picture.icon
                : picture.icon.length > 0 ? "image://icon/" + picture.icon : ""
        }
    }
    SearchFilePicture {
        host: picture.host
        anchors.fill: parent
        visible: picture.sort === "file"
        icon: visible ? picture.icon : ""
        preview: visible ? picture.preview : ""
    }
    SearchCopyPicture {
        host: picture.host
        visible: picture.sort === "copy"
        anchors.centerIn: parent
        scale: picture.height / Look.searchPageHeight
        picture: visible ? picture.preview : ""
        app: visible ? picture.app : ""
    }
}

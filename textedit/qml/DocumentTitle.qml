import QtQuick
import WaveOS.Design

// The document's name after the traffic lights, as a window with a toolbar sets its title:
// bold 15, black at 65% in the window in use (measured) and 33% in another, with the
// document's icon before it (the proxy icon, once it has a file) and "Edited" after it
// while it has unsaved changes.
Row {
    id: title

    property string text
    property string iconName
    property bool edited: false
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property color ink: Qt.rgba(colors.controlFill.r, colors.controlFill.g, colors.controlFill.b,
                                         windowActive ? Look.titleInkActive : Look.titleInkInactive)

    spacing: Look.proxyIconSpacing

    Image {
        anchors.verticalCenter: parent.verticalCenter
        visible: title.iconName !== ""
        width: Look.proxyIconSize
        height: Look.proxyIconSize
        sourceSize: Qt.size(Look.proxyIconSize * 2, Look.proxyIconSize * 2)
        source: title.iconName !== "" ? "image://icon/" + title.iconName : ""
        opacity: title.windowActive ? 1 : 0.5
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: title.text
        color: title.ink
        font.pixelSize: Look.titleSize
        font.weight: Font.Bold
        elide: Text.ElideMiddle
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: title.edited
        text: "— Edited"
        color: title.colors.labelsTertiary
        font.pixelSize: Look.titleSize
        font.weight: Font.Bold
    }
}

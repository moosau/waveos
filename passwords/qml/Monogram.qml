import QtQuick
import WaveOS.Design
import WaveOSPasswords

// An entry's picture, as Passwords draws one for a website it has no icon of: the first
// letter of its name, white, on a grey rounded square. A Wi-Fi network has the Wi-Fi
// symbol on blue.
Rectangle {
    id: monogram

    property real size: 30
    property string title
    property bool wifi: false

    width: size
    height: size
    color: wifi ? Look.wifiColor : Look.monogramColor

    Text {
        anchors.centerIn: parent
        visible: !monogram.wifi
        text: (monogram.title || "?").trim().charAt(0).toUpperCase()
        color: "white"
        font.pixelSize: Math.round(monogram.size * Look.monogramLetter)
        font.weight: Font.Light
    }
    SymbolIcon {
        anchors.centerIn: parent
        visible: monogram.wifi
        size: monogram.size * 0.6
        source: Look.sym("wifi")
        color: "white"
    }
}

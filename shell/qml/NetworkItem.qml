import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A Wi-Fi network in the Wi-Fi menu, as the design draws one: a round disc with a sign that
// says how strong it is, the accent colour with the sign in white if it is the one joined,
// its name, and at the end a lock if it wants a password (Look.statusMenu…). Chosen, it is
// joined, or left if it is the one joined.
D.MenuItem {
    id: entry

    // {name, strength, secure, known, joined, away?}
    required property var wifi
    // It is being joined now.
    property bool joining: false

    signal passwordWanted(string name)

    readonly property bool lit: entry.wifi.joined || entry.joining
    readonly property real inset: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]

    implicitHeight: Look.statusMenuRowHeight
    implicitWidth: Look.statusMenuWidth - D.Tokens.menuLooks.padding[1] - D.Tokens.menuLooks.padding[3]
    leftPadding: inset
    rightPadding: inset

    function activateNetwork() {
        if (entry.joining) {
            return;
        }
        if (entry.wifi.joined) {
            network.leave();
            return;
        }
        if (entry.wifi.secure && !entry.wifi.known) {
            entry.passwordWanted(entry.wifi.name);
        } else {
            network.join(entry.wifi.name);
        }
    }

    onTriggered: activateNetwork()

    contentItem: Item {
        Rectangle {
            id: disc
            anchors.verticalCenter: parent.verticalCenter
            width: Look.statusMenuDisc
            height: Look.statusMenuDisc
            radius: width / 2
            color: entry.lit ? entry.colors.accent : entry.colors.fillsVibrantSecondaryAlpha
            // Fainter while it is still being joined.
            opacity: entry.joining ? 0.5 : 1

            Sign {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Look.statusMenuWifiDrop
                shape: "wifi"
                bars: entry.wifi.strength >= 66 ? 3 : entry.wifi.strength >= 33 ? 2 : 1
                ink: entry.lit ? entry.colors.labelsWhite : entry.colors.labelsPrimary
                scale: Look.statusMenuWifiScale
            }
        }
        Text {
            x: Look.statusMenuNameEdge - Look.statusMenuInset
            y: Look.statusMenuRowBaseline - baselineOffset
            width: Math.min(implicitWidth, Look.networkNameWidth)
            text: entry.wifi.name
            elide: Text.ElideRight
            color: entry.tint(D.Tokens.menuLooks.idle.label)
            font: entry.font
            textFormat: Text.PlainText
        }
        D.SymbolIcon {
            visible: entry.wifi.secure
            anchors.right: parent.right
            anchors.rightMargin: Look.statusMenuLockEnd - Look.statusMenuInset
            anchors.verticalCenter: parent.verticalCenter
            width: Look.statusMenuLockSize
            height: Look.statusMenuLockSize
            source: "qrc:/symbols/lock.svg"
            color: entry.colors.labelsVibrantSecondaryAlpha
        }
    }

    // The pointer over a network shows as a faint wash, as on the design, not as the accent.
    background: D.SquircleRect {
        radius: entry.geometry.highlightRadius
        color: entry.highlighted ? entry.tint(D.Tokens.menuLooks.open.highlight) : "transparent"
    }
}

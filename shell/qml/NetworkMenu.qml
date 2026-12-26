import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The menu under the network sign in the menu bar, laid out as the design's Wi-Fi menu
// (Look.statusMenu…): "Wi-Fi" and its switch, the networks whose password is kept under
// "Known Networks", the others under "Other Networks", which opens in place to show them
// with a hidden network and a personal hotspot after them, and the way to the rest in
// Settings. A machine without Wi-Fi has "Network" there, with networking's switch and how
// its cable is.
DropMenu {
    id: menu

    // A network was pressed that cannot be joined without asking for its password.
    signal passwordWanted(string name)
    // Join a network that does not show itself in a scan.
    signal otherWanted()

    // Networks are listed at all.
    readonly property bool listing: network.wifiPresent && network.networkingOn && network.wifiOn
    readonly property var known: listing ? network.networks.filter(wifi => wifi.known || wifi.joined) : []
    readonly property var others: listing && menu.showOthers
        ? network.networks.filter(wifi => !wifi.known && !wifi.joined) : []
    // "Other Networks" is open, showing them.
    property bool showOthers: false

    // Where in the menu `entry` is, so that networks can be put in just before it.
    function place(entry) {
        for (let i = 0; i < menu.count; i++) {
            if (menu.itemAt(i) === entry) {
                return i;
            }
        }
        return menu.count;
    }

    // An entry set in as far as the rest of the menu (Look.statusMenuInset).
    component Entry: DropMenuItem {
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
    }
    // A line between groups, as long as the rest of the menu is wide.
    component Line: DropMenuSeparator {
        leftPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[3]
        rightPadding: Look.statusMenuInset - D.Tokens.menuLooks.padding[1]
    }

    panelWidth: Look.statusMenuWidth
    onAboutToShow: network.search()

    StatusMenuText {
        kind: "title"
        text: network.wifiPresent ? "Wi-Fi" : "Network"
        hasSwitch: true
        on: network.wifiPresent ? network.wifiOn && network.networkingOn : network.networkingOn
        onFlipped: {
            if (!network.wifiPresent) {
                network.networkingOn = !network.networkingOn;
            } else if (!network.networkingOn) {
                // Wi-Fi's switch also brings networking back when it was off.
                network.networkingOn = true;
                network.wifiOn = true;
            } else {
                network.wifiOn = !network.wifiOn;
            }
        }
    }
    StatusMenuText {
        kind: "subtitle"
        present: !network.wifiPresent || network.wired
        text: network.wired ? "Ethernet: Connected" : network.networkingOn ? "Ethernet: Not Connected" : "Networking Off"
    }
    Line {}

    StatusMenuText {
        kind: "heading"
        present: menu.known.length > 0
        text: menu.known.length === 1 ? "Known Network" : "Known Networks"
    }
    Instantiator {
        model: menu.known

        delegate: NetworkItem {
            required property var modelData
            wifi: modelData
            joining: network.joining === modelData.name
            onPasswordWanted: name => menu.passwordWanted(name)
        }
        onObjectAdded: (index, object) => menu.insertItem(menu.place(knownEnd), object)
        onObjectRemoved: (index, object) => menu.removeItem(object)
    }
    Line {
        id: knownEnd
        present: menu.known.length > 0
    }

    // "Other Networks": pressed, it shows them under it, or hides them again. It is not an
    // entry of the menu, which would close the menu when chosen.
    Item {
        id: othersRow
        readonly property bool present: menu.listing
        visible: present
        height: present ? implicitHeight : 0
        implicitHeight: Look.statusMenuHeadingHeight
        implicitWidth: Look.statusMenuWidth - D.Tokens.menuLooks.padding[1] - D.Tokens.menuLooks.padding[3]

        D.SquircleRect {
            x: -D.Tokens.menuLooks.highlightOutset
            width: parent.width + 2 * D.Tokens.menuLooks.highlightOutset
            height: parent.height
            radius: D.Tokens.menuLooks.highlightRadius
            visible: hover.hovered
            color: D.Tokens.colors.fillsVibrantSecondaryAlpha
        }
        StatusMenuText {
            width: parent.width
            kind: "heading"
            text: "Other Networks"
        }
        // Its two strokes are drawn solid and the whole made see-through once, so that
        // they are not darker where they meet.
        Sign {
            readonly property color tone: D.Tokens.colors.labelsVibrantSecondaryAlpha
            anchors.right: parent.right
            anchors.rightMargin: Look.statusMenuChevronEnd - D.Tokens.menuLooks.padding[1]
            anchors.verticalCenter: parent.verticalCenter
            shape: "chevron"
            ink: Qt.rgba(tone.r, tone.g, tone.b, 1)
            opacity: tone.a
            layer.enabled: true
            rotation: menu.showOthers ? 90 : 0
        }
        HoverHandler {
            id: hover
        }
        TapHandler {
            onTapped: menu.showOthers = !menu.showOthers
        }
    }
    Instantiator {
        model: menu.others

        delegate: NetworkItem {
            required property var modelData
            wifi: modelData
            joining: network.joining === modelData.name
            onPasswordWanted: name => menu.passwordWanted(name)
        }
        onObjectAdded: (index, object) => menu.insertItem(menu.place(looking), object)
        onObjectRemoved: (index, object) => menu.removeItem(object)
    }
    StatusMenuText {
        id: looking
        present: menu.listing && menu.showOthers && menu.others.length === 0 && !network.hotspotOn
        text: "Looking for networks…"
    }
    Entry {
        present: menu.listing && menu.showOthers
        text: "Other Network…"
        onTriggered: menu.otherWanted()
    }
    Entry {
        present: menu.listing && menu.showOthers
        text: network.hotspotOn ? "Turn Off Personal Hotspot" : "Personal Hotspot"
        onTriggered: network.hotspotOn = !network.hotspotOn
    }
    StatusMenuText {
        present: menu.listing && menu.showOthers && network.hotspotOn && network.hotspotPassword.length > 0
        text: network.hotspotName + " · " + network.hotspotPassword
    }
    Line {
        present: menu.listing
    }

    Entry {
        implicitHeight: Look.networkSettingsHeight
        bottomPadding: 2 * Look.statusMenuSettingsRise
        text: network.wifiPresent ? "Wi-Fi Settings…" : "Network Settings…"
        // Settings has a Wi-Fi pane of its own, as WaveOS has; without Wi-Fi, Network.
        onTriggered: machine.openSettings(network.wifiPresent ? "Wi-Fi" : "Network")
    }
}

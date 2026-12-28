import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

// The status signs, in WaveOS's order: what belongs to the machine first, then
// Search, Control Center, and the clock at the very end.
Row {
    id: statusRow
    required property var owner
    required property var menuForTray
    required property var traySource
    required property var controls
    required property var notificationsPanel

    // A part of the clock at the end of the bar.
    component ClockText: Text {
        color: Look.barText
        font.pixelSize: Look.barTextSize
        font.weight: Look.barTextWeight
        font.letterSpacing: Look.barTextSpacing
    }
    anchors.right: parent.right
    anchors.rightMargin: Look.barEndPadding
    height: parent.height
    spacing: Look.statusSpacing

    // While the screen is being recorded, WaveOS's stop button: a square in a ring.
    // Pressed, the recording ends and is saved (Screenshot.cpp).
    BarItem {
        visible: screenshot.recording
        padding: Look.statusPadding
        onPressed: screenshot.stopRecording()

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 1.5
                border.color: Look.barText
                antialiasing: true
            }
            Rectangle {
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: 1
                color: Look.barText
                antialiasing: true
            }
        }
    }
    // Other apps' status icons (StatusNotifier), first, left of WaveOS's own, as
    // WaveOS puts third-party menu bar extras. An icon in one colour is drawn in the
    // bar's, as a template image is; one in colour as it is. A press opens the
    // app's menu for it as one of the bar's own menus (or, with no menu, tells the
    // app it was pressed); the middle button and the wheel are the app's to use.
    Repeater {
        model: statusNotifier.items

        BarItem {
            id: trayItem
            required property var modelData
            readonly property D.Menu menu: statusRow.menuForTray
            readonly property bool hasMenu: trayItem.modelData.menuPath.length > 0
            padding: Look.statusPadding
            takesOtherButtons: true
            open: statusRow.owner.openItem === trayItem
            // Where it is on the screen, for the app.
            function spot() {
                const at = trayItem.mapToGlobal(trayItem.width / 2, trayItem.height);
                return Qt.point(Math.round(at.x), Math.round(at.y));
            }
            function prepare(ready) {
                statusRow.owner.trayOwner = trayItem;
                statusRow.traySource.service = trayItem.modelData.service;
                statusRow.traySource.path = trayItem.modelData.menuPath;
                const request = statusRow.owner.menuRequest;
                statusRow.traySource.requestEntries(0, entries => {
                    if (request !== statusRow.owner.menuRequest || statusRow.owner.openItem !== trayItem) return;
                    statusRow.owner.fill(statusRow.menuForTray, entries, statusRow.traySource);
                    ready();
                });
            }
            onPressed: {
                statusRow.controls.close();
                statusRow.notificationsPanel.close();
                if (trayItem.hasMenu) {
                    statusRow.owner.press(trayItem, statusRow.menuForTray);
                } else {
                    statusRow.owner.shut(true);
                    const at = trayItem.spot();
                    statusNotifier.activate(trayItem.modelData.key, at.x, at.y);
                }
            }
            onEntered: if (trayItem.hasMenu) statusRow.owner.point(trayItem, statusRow.menuForTray)
            onOtherPressed: button => {
                const at = trayItem.spot();
                if (button === Qt.MiddleButton) {
                    statusNotifier.secondaryActivate(trayItem.modelData.key, at.x, at.y);
                } else if (trayItem.hasMenu) {
                    statusRow.controls.close();
                    statusRow.notificationsPanel.close();
                    statusRow.owner.press(trayItem, statusRow.menuForTray);
                } else {
                    statusNotifier.contextMenu(trayItem.modelData.key, at.x, at.y);
                }
            }

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Look.trayIconSize
                height: Look.trayIconSize
                sourceSize: Qt.size(2 * Look.trayIconSize, 2 * Look.trayIconSize)
                fillMode: Image.PreserveAspectFit
                cache: false
                source: "image://tray/" + trayItem.modelData.key + "/" + Look.barText.toString().replace("#", "")
                        + "/" + trayItem.modelData.revision
            }
            WheelHandler {
                onWheel: event => statusNotifier.scroll(trayItem.modelData.key,
                                                        event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x,
                                                        event.angleDelta.y === 0)
            }

        }
    }
    // The input menu, as WaveOS shows it once there is more than one input
    // source: the short name of the layout typed with, and a menu to switch.
    BarItem {
        id: inputItem
        readonly property D.Menu menu: inputMenu
        visible: inputSources.sources.length > 1
        padding: Look.statusPadding
        rise: Look.barTextRise
        open: statusRow.owner.openItem === inputItem
        onPressed: {
            statusRow.controls.close();
            statusRow.notificationsPanel.close();
            statusRow.owner.press(inputItem, inputMenu);
        }
        onEntered: statusRow.owner.point(inputItem, inputMenu)

        Text {
            text: (inputSources.sources[inputSources.current] ?? { label: "" }).label
            color: Look.barText
            font.pixelSize: Look.statusTextSize
            font.weight: Look.barTextWeight
            font.letterSpacing: Look.barTextSpacing
        }

        DropMenu {
            id: inputMenu
            hasCheckColumn: true
            onAboutToHide: statusRow.owner.closed(inputItem)

            Instantiator {
                model: inputSources.sources
                delegate: DropMenuItem {
                    required property var modelData
                    required property int index
                    text: modelData.name
                    checkable: true
                    checked: index === inputSources.current
                    onTriggered: inputSources.select(index)
                }
                onObjectAdded: (index, object) => inputMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => inputMenu.removeItem(object)
            }
            DropMenuSeparator {}
            DropMenuItem {
                text: "Keyboard Settings…"
                onTriggered: machine.openSettings("Keyboard")
            }
        }
    }
    // The network: its sign says how the machine is connected, and its menu has
    // the Wi-Fi networks to join. Sound lives in Control Center, not here.
    StatusIcon {
        id: networkItem
        readonly property D.Menu menu: networkMenu
        // Settings > Menu Bar's Wi-Fi: the network's item, unless left out there.
        visible: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "WiFi", true)
        // The shell's own signs for a cable and for Wi-Fi, by what the network
        // says its sign is; a hotspot keeps the icon set's.
        readonly property string kind: network.icon
        shape: kind.indexOf("hotspot") >= 0 ? "" : kind.indexOf("wired") >= 0 ? "wired" : "wifi"
        icon: kind
        bars: kind.indexOf("excellent") >= 0 ? 3 : kind.indexOf("good") >= 0 ? 2
            : kind.indexOf("signal-ok") >= 0 || kind.indexOf("weak") >= 0 ? 1 : 0
        off: kind.indexOf("offline") >= 0 || kind.indexOf("disabled") >= 0
        open: statusRow.owner.openItem === networkItem
        onPressed: {
            statusRow.controls.close();
            statusRow.notificationsPanel.close();
            statusRow.owner.press(networkItem, networkMenu);
        }
        onEntered: statusRow.owner.point(networkItem, networkMenu)

        NetworkMenu {
            id: networkMenu
            onAboutToHide: statusRow.owner.closed(networkItem)
            onPasswordWanted: name => statusRow.owner.askPassword(name)
            onOtherWanted: statusRow.owner.askOtherNetwork()
        }
    }
    // The battery, with how full it is in figures before it if that is asked for.
    // Its menu says what the machine runs on and has the energy modes.
    BarItem {
        id: batteryItem
        readonly property D.Menu menu: batteryMenu
        visible: battery.present && shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "Battery", true)
        padding: Look.statusPadding
        spacing: 4
        open: statusRow.owner.openItem === batteryItem
        onPressed: {
            statusRow.controls.close();
            statusRow.notificationsPanel.close();
            statusRow.owner.press(batteryItem, batteryMenu);
        }
        onEntered: statusRow.owner.point(batteryItem, batteryMenu)

        BatteryMenu {
            id: batteryMenu
            onAboutToHide: statusRow.owner.closed(batteryItem)
        }

        Text {
            visible: battery.showPercent
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Look.barTextRise
            text: battery.percent + "%"
            color: Look.barText
            font.pixelSize: Look.barTextSize
            font.weight: Look.barTextWeight
            font.letterSpacing: Look.barTextSpacing
        }
        Sign {
            anchors.verticalCenter: parent.verticalCenter
            shape: "battery"
            level: battery.percent / 100
            ink: Look.barText
        }
    }
    // Search: a magnifying glass, unless Settings > Menu Bar leaves it out.
    // Pin an existing Control Center pane without duplicating device state.
    component PinnedControl: BarItem {
        id: pinned
        required property string key
        required property string symbol
        readonly property string kind: key.toLowerCase()
        visible: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", key, false)
        padding: Look.statusPadding
        open: statusRow.controls.shown && statusRow.controls.detail === kind
        Accessible.name: key
        onPressed: {
            statusRow.notificationsPanel.close();
            statusRow.owner.shut(true);
            if (open) {
                statusRow.controls.close();
            } else {
                statusRow.controls.open();
                statusRow.controls.openDetail(kind);
            }
        }
        D.SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: Look.focusMoonSize
            source: "qrc:/symbols/" + pinned.symbol + ".svg"
            color: Look.barText
        }
    }
    PinnedControl { key: "Bluetooth"; symbol: "bluetooth" }
    PinnedControl {
        key: "Sound"
        symbol: machine.muted || machine.volume <= 0 ? "volume-muted"
            : machine.volume < 0.5 ? "volume-low" : "volume-high"
    }
    PinnedControl { key: "Display"; symbol: "display" }

    StatusIcon {
        visible: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "Search", true)
        shape: "search"
        open: search.open
        onPressed: {
            statusRow.controls.close();
            statusRow.notificationsPanel.close();
            statusRow.owner.shut(true);
            search.open = !search.open;
        }
    }
    // Do Not Disturb is on: a moon, as the design shows while a Focus is on. Its menu
    // is a small Focus menu: Do Not Disturb, ticked, to turn it off, and the
    // notifications' settings.
    BarItem {
        id: focusItem
        readonly property D.Menu menu: focusMenu
        // Settings > Menu Bar: Focus shown while it is on (as WaveOS's "Show When
        // Active"), always, or not at all.
        readonly property string showing: shellPrefs.revision >= 0 ? shellPrefs.read("MenuBar", "Focus", "active") : "active"
        visible: showing === "always" || (showing === "active" && notifications.doNotDisturb)
        padding: Look.statusPadding
        open: statusRow.owner.openItem === focusItem
        onPressed: {
            statusRow.controls.close();
            statusRow.notificationsPanel.close();
            statusRow.owner.press(focusItem, focusMenu);
        }
        onEntered: statusRow.owner.point(focusItem, focusMenu)

        D.SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: Look.focusMoonSize
            source: "qrc:/symbols/focus.svg"
            color: Look.barText
        }

        DropMenu {
            id: focusMenu
            hasCheckColumn: true
            onAboutToHide: statusRow.owner.closed(focusItem)

            DropMenuItem {
                text: "Do Not Disturb"
                checked: notifications.doNotDisturb
                onTriggered: notifications.doNotDisturb = !notifications.doNotDisturb
            }
            DropMenuSeparator {}
            DropMenuItem {
                text: "Focus Settings…"
                onTriggered: machine.openSettings("Notifications")
            }
        }
    }
    // Control Center: two switches, as on WaveOS.
    StatusIcon {
        shape: "toggles"
        open: statusRow.controls.shown
        onPressed: {
            statusRow.notificationsPanel.close();
            statusRow.owner.shut(true);
            statusRow.controls.toggle();
        }
    }
    // The date and time, which open Notification Center. Unlike the status signs
    // while their menus are open, it is not lit while Notification Center is:
    // measured on the design, the bar round the clock is the bare bar, no capsule.
    BarItem {
        padding: Look.statusPadding
        rise: Look.barTextRise
        onPressed: {
            statusRow.controls.close();
            statusRow.owner.shut(true);
            statusRow.notificationsPanel.toggle();
        }

        // The date, the time and AM or PM apart, for the gaps between them that
        // WaveOS has (Look.clockDateGap, clockHalfGap).
        ClockText {
            id: clockDate
            visible: text.length > 0
        }
        Item {
            visible: clockDate.visible
            width: Look.clockDateGap
            height: 1
        }
        ClockText {
            id: clock
            function tell() {
                const now = new Date();
                clockDate.text = Look.clockDateFormat ? Qt.formatDate(now, Look.clockDateFormat) : "";
                text = Look.clockTime(now, Look.clockSeconds);
                clockHalf.text = Look.clockShowsHalf ? Qt.formatTime(now, "AP") : "";
            }
            Component.onCompleted: tell()
            Connections {
                target: shellPrefs
                function onChanged() {
                    clock.tell();
                }
            }
        }
        Item {
            visible: clockHalf.text.length > 0
            width: Look.clockHalfGap
            height: 1
        }
        ClockText {
            id: clockHalf
            visible: text.length > 0
        }
        Timer {
            interval: 1000
            running: true
            repeat: true
            onTriggered: clock.tell()
        }
    }
}

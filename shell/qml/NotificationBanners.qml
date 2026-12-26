pragma ComponentBehavior: Bound
import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// Notification banners, as the design shows them: each notification that is to show slides
// in at the top right, under the menu bar (or where Settings > Notifications puts them),
// stays for the time chosen there and slides back out; it is kept meanwhile while the
// pointer is over it. A click opens it (the app's default action, else the app), the ×
// takes it away, and its actions show while the pointer is over it. Several stack, the
// latest nearest the menu bar. Notifications (C++) says which to show: none while Do Not
// Disturb is on or for an app switched off in Settings.
//
// The window is as wide as the screen and as tall as the banners, along its top (or
// bottom) edge; it takes clicks only on the banners themselves, and is gone when there
// are none. Opening Notification Center puts the banners away: they are in its list.
Window {
    id: banners

    readonly property bool atBottom: notifications.bannerPosition >= 4
    // Where a banner's left edge is, by the place chosen.
    readonly property real cardX: {
        const side = notifications.bannerPosition % 3;
        return side === 1 ? Look.notificationBannerEdge
            : side === 2 ? (width - D.Tokens.notificationLooks.width) / 2
            : width - Look.notificationBannerEdge - D.Tokens.notificationLooks.width;
    }
    // How far one comes from: past the screen's edge, shadow and all; from the left at
    // the left, else from the right.
    readonly property real travel: notifications.bannerPosition % 3 === 1
        ? -(cardX + D.Tokens.notificationLooks.width + Look.glassShadowSide)
        : width - cardX + Look.glassShadowSide

    property date now: new Date()

    width: Screen.width
    height: Math.max(1, stack.height + Look.notificationBannerTop + Look.glassShadowBottom)
    visible: shown.count > 0
    color: "transparent"
    title: "Notifications"

    LayerShell.Window.scope: "notification"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: (banners.atBottom ? LayerShell.Window.AnchorBottom : LayerShell.Window.AnchorTop)
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // Under the menu bar, which keeps its height clear.
    LayerShell.Window.exclusionZone: 0

    // The banners up: {nid, payload (the notification as JSON), leaving}.
    ListModel {
        id: shown
    }

    function find(id) {
        for (let i = 0; i < shown.count; i++) {
            if (shown.get(i).nid === id) {
                return i;
            }
        }
        return -1;
    }
    function arrive(notification) {
        if (ShellState.notificationCenterShown) {
            return;
        }
        banners.now = new Date();
        const payload = JSON.stringify(notification);
        const at = find(notification.id);
        if (at >= 0) {
            shown.setProperty(at, "payload", payload);
            shown.setProperty(at, "leaving", false);
            shown.setProperty(at, "fresh", shown.get(at).fresh + 1);
            return;
        }
        // The oldest make way.
        let staying = 0;
        for (let i = 0; i < shown.count; i++) {
            staying += shown.get(i).leaving ? 0 : 1;
        }
        for (let i = banners.atBottom ? 0 : shown.count - 1; staying >= Look.notificationBannersShown && i >= 0 && i < shown.count; i += banners.atBottom ? 1 : -1) {
            if (!shown.get(i).leaving) {
                shown.setProperty(i, "leaving", true);
                notifications.bannerGone(shown.get(i).nid);
                staying--;
            }
        }
        const entry = { nid: notification.id, payload: payload, leaving: false, fresh: 0 };
        if (banners.atBottom) {
            shown.append(entry);
        } else {
            shown.insert(0, entry);
        }
    }
    function leave(id) {
        const at = find(id);
        if (at >= 0) {
            shown.setProperty(at, "leaving", true);
        }
    }

    Connections {
        target: notifications
        function onBanner(notification) { banners.arrive(notification) }
        function onWithdrawn(id) { banners.leave(id) }
    }
    // Notification Center opened: the banners go into it.
    Connections {
        target: ShellState
        function onNotificationCenterShownChanged() {
            if (ShellState.notificationCenterShown) {
                for (let i = 0; i < shown.count; i++) {
                    if (!shown.get(i).leaving) {
                        shown.setProperty(i, "leaving", true);
                        notifications.bannerGone(shown.get(i).nid);
                    }
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: banners.visible
        repeat: true
        onTriggered: banners.now = new Date()
    }

    Column {
        id: stack
        y: banners.atBottom ? banners.height - height - Look.notificationBannerTop : Look.notificationBannerTop
        width: banners.width
        spacing: 0

        Repeater {
            model: shown

            Item {
                id: slot

                required property int index
                required property int nid
                required property string payload
                required property bool leaving
                required property int fresh

                readonly property var notification: JSON.parse(payload)
                // 1 off the screen, 0 in its place.
                property real away: 1
                // How much of its height it keeps: it closes up once it has slid out.
                property real kept: 1

                width: stack.width
                height: (card.height + Look.notificationBannerGap) * kept
                clip: false

                Component.onCompleted: comeIn.start()
                onLeavingChanged: {
                    if (leaving) {
                        comeIn.stop();
                        goOut.start();
                    } else {
                        // Sent again while on its way out: it comes back.
                        goOut.stop();
                        slot.kept = 1;
                        comeIn.start();
                    }
                }
                // Shown again with what is new: its time starts over.
                onFreshChanged: if (stay.running) stay.restart()

                NumberAnimation {
                    id: comeIn
                    target: slot
                    property: "away"
                    to: 0
                    duration: D.Motion.spatial
                    easing.type: D.Motion.outCubic
                }
                SequentialAnimation {
                    id: goOut
                    NumberAnimation {
                        target: slot
                        property: "away"
                        to: 1
                        duration: D.Motion.control
                        easing.type: D.Motion.outCubic
                    }
                    NumberAnimation {
                        target: slot
                        property: "kept"
                        to: 0
                        duration: D.Motion.control
                        easing.type: D.Motion.outCubic
                    }
                    ScriptAction {
                        script: {
                            const at = banners.find(slot.nid);
                            if (at >= 0) {
                                shown.remove(at);
                            }
                        }
                    }
                }

                // Its time on the screen, from when it is in place, held while the pointer
                // is over it; none for one kept until dismissed.
                Timer {
                    id: stay
                    interval: Math.max(1000, slot.notification.bannerTime || 0)
                    running: slot.notification.bannerTime > 0 && !slot.leaving && !comeIn.running && !card.hovered
                    onTriggered: {
                        notifications.bannerGone(slot.nid);
                        banners.leave(slot.nid);
                    }
                }

                NotificationCard {
                    id: card
                    x: banners.cardX + slot.away * banners.travel
                    y: banners.atBottom ? Look.notificationBannerGap : 0
                    width: D.Tokens.notificationLooks.width
                    notification: slot.notification
                    now: banners.now
                    maskInput: true
                    onClicked: notifications.activate(slot.nid, "default", banners)
                    onActed: key => notifications.activate(slot.nid, key, banners)
                    onClosed: notifications.dismiss(slot.nid)
                }
            }
        }
    }
}

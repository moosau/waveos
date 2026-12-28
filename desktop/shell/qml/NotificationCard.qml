pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell

// One notification, as a banner and in Notification Center's list both show it: the
// design system's Notification (the app's icon, the title in bold, the message, when it
// came) on the shell's glass. While the pointer is over it, a round × at its top left
// takes it away, and its actions show at its end in place of the time: the one action
// as a capsule of its own, more behind "Options", which opens them as a list under the
// message. A click anywhere else is the notification's own (clicked).
Item {
    id: card

    // As Notifications.delivered holds it.
    property var notification: ({})
    // Now, for "now" and "5m ago".
    property date now: new Date()
    // The × at the top left while the pointer is over the card.
    property bool closable: true
    // The actions at the end while the pointer is over the card.
    property bool actionable: true
    property bool shadow: true
    // Set on cards in a window of their own (the banners): the window then takes clicks
    // only on the cards.
    property bool maskInput: false
    // What is said at the end in place of the time (a stack's count), if anything.
    property string timeText: ""

    readonly property bool hovered: hover.hovered
    // Settings > Notifications' Show previews: Never shows only the app and that it sent
    // something, as WaveOS does. (When Unlocked is Always here: no banner shows while locked.)
    readonly property bool preview: shellPrefs.revision >= 0 && shellPrefs.read(D.ShellSettings.previewGroup, D.ShellSettings.previewKey, D.ShellSettings.previewDefault) !== "never"
    readonly property var actions: notification.actions || []
    property bool optionsOpen: false

    signal clicked()
    signal closed()
    signal acted(string key)

    implicitWidth: D.Tokens.notificationLooks.width
    implicitHeight: face.implicitHeight + (options.visible ? options.height : 0)

    onHoveredChanged: if (!hovered) optionsOpen = false

    // When it came, as WaveOS says it: "now" in the first minute, then minutes and hours
    // ago through the day, then "Yesterday", then the date.
    function ago(when) {
        const seconds = (card.now.getTime() - when) / 1000;
        if (!when || seconds < 60) {
            return "now";
        }
        if (seconds < 3600) {
            return Math.floor(seconds / 60) + "m ago";
        }
        const then = new Date(when);
        if (then.toDateString() === card.now.toDateString()) {
            return Math.floor(seconds / 3600) + "h ago";
        }
        const yesterday = new Date(card.now.getTime() - 86400000);
        if (then.toDateString() === yesterday.toDateString()) {
            return "Yesterday";
        }
        return Qt.formatDate(then, "d MMM");
    }

    Glass {
        anchors.fill: parent
        radius: D.Tokens.notificationLooks.radius
        shadow: card.shadow
        maskInput: card.maskInput
    }

    D.Notification {
        id: face
        width: parent.width
        icon.source: card.notification.icon || ""
        title: card.preview ? card.notification.title || card.notification.appName || "" : card.notification.appName || ""
        text: card.preview ? card.notification.body || "" : "Notification"
        bodyLines: Look.notificationBodyLines
        textFormat: Text.StyledText
        dark: Look.dark
        time: actionsRow.visible ? "" : card.timeText !== "" ? card.timeText : card.ago(card.notification.time)
        imageSource: card.preview ? card.notification.image || "" : ""
        // The glass is the card's, under the options too.
        background: null
        onClicked: card.clicked()
    }

    // The actions, at the end of the top line, over where the time was.
    Row {
        id: actionsRow
        visible: card.actionable && card.hovered && card.actions.length > 0
        anchors.right: parent.right
        anchors.rightMargin: D.Tokens.notificationLooks.padding[1]
        y: D.Tokens.notificationLooks.padding[0] - 3
        spacing: 6

        Repeater {
            model: card.actions.length === 1 ? card.actions : [{ key: "", label: "Options" }]

            Rectangle {
                id: capsule
                required property var modelData
                width: label.implicitWidth + 2 * Look.notificationActionPadding + (modelData.key === "" ? 12 : 0)
                height: Look.notificationActionHeight
                radius: height / 2
                color: tap.pressed ? Look.notificationActionFillPressed : Look.notificationCloseFill
                border.width: 0.5
                border.color: Look.notificationActionFill

                Text {
                    id: label
                    x: Look.notificationActionPadding
                    anchors.verticalCenter: parent.verticalCenter
                    text: capsule.modelData.label
                    color: Look.notificationHeaderInk
                    font: D.Tokens.caption1Emphasized
                }
                D.Glyph {
                    visible: capsule.modelData.key === ""
                    anchors.right: parent.right
                    anchors.rightMargin: Look.notificationActionPadding - 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    name: card.optionsOpen ? "chevronUp" : "chevronDown"
                    size: 8
                    weight: Font.Bold
                    color: Look.notificationHeaderInk
                }
                D.ActionArea {
                    label: capsule.modelData.label
                    id: tap
                    onClicked: {
                        if (capsule.modelData.key === "") {
                            card.optionsOpen = !card.optionsOpen;
                        } else {
                            card.acted(capsule.modelData.key);
                        }
                    }
                }
            }
        }
    }

    // "Options" opened: every action, a row each, under the message.
    Column {
        id: options
        visible: card.optionsOpen
        y: face.height
        width: parent.width
        bottomPadding: 6

        Repeater {
            model: card.optionsOpen ? card.actions : []

            Item {
                id: row
                required property var modelData
                width: options.width
                height: 28

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    radius: 7
                    color: Look.menuHighlight
                    visible: rowHover.hovered
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: D.Tokens.notificationLooks.padding[3]
                    width: parent.width - 2 * x
                    elide: Text.ElideRight
                    text: row.modelData.label
                    color: rowHover.hovered ? "white" : Look.notificationHeaderInk
                    font: D.Tokens.bodyRegular
                }
                HoverHandler {
                    id: rowHover
                }
                D.ActionArea {
                    label: row.modelData.label
                    onClicked: card.acted(row.modelData.key)
                }
            }
        }
    }

    HoverHandler {
        id: hover
    }

    // The ×.
    Item {
        visible: card.closable && card.hovered
        x: Look.notificationCloseInset - width / 2
        y: Look.notificationCloseInset - height / 2
        width: Look.notificationCloseSize
        height: Look.notificationCloseSize

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: closeTap.pressed ? Look.notificationActionFillPressed : Look.notificationCloseFill
            border.width: 0.5
            border.color: Look.dark ? Look.glassHairlineDark : Qt.rgba(0, 0, 0, 0.14)
        }
        D.Glyph {
            anchors.centerIn: parent
            width: 8
            height: 8
            name: "close"
            size: 8
            weight: Font.Bold
            color: Look.notificationCloseInk
        }
        D.ActionArea {
            label: qsTr("Dismiss notification")
            id: closeTap
            onClicked: card.closed()
        }
    }
}

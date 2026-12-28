pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The notifications in Notification Center, over its widgets, as the design lists them:
// an app's notifications are one stack, the apps in the order of their latest, the
// latest first. A stack shows its latest notification whole and the edges of those under
// it; a click opens it into all of them, under a header with the app's name, "Show Less"
// and a × that clears them. A notification clicked opens (its app's default action, else
// the app) and closes Notification Center; the × on one, while the pointer is over it,
// takes that one away, or the whole stack while the stack is closed.
//
// It scrolls when there are more than fit (maximumHeight).
Item {
    id: list

    property date now: new Date()
    // The window it is in, for the token that brings an app's window forward.
    property var window: null
    property real maximumHeight: 600
    // The apps whose stacks are open, by `app`.
    property var expanded: ({})

    // A notification was opened from the list.
    signal opened()

    // [{app, appName, items}], in the order of each app's latest.
    readonly property var groups: {
        const byApp = {};
        const order = [];
        for (const each of notifications.delivered) {
            if (byApp[each.app] === undefined) {
                byApp[each.app] = { app: each.app, appName: each.appName, items: [] };
                order.push(byApp[each.app]);
            }
            byApp[each.app].items.push(each);
        }
        return order;
    }

    function setExpanded(app, open) {
        const now = Object.assign({}, expanded);
        if (open) {
            now[app] = true;
        } else {
            delete now[app];
        }
        expanded = now;
    }
    function open(notification) {
        notifications.activate(notification.id, "default", list.window);
        list.opened();
    }

    width: D.Tokens.notificationLooks.width
    implicitHeight: Math.min(column.implicitHeight, maximumHeight)
    visible: groups.length > 0

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        interactive: contentHeight > height
        // Cut off only when it scrolls: the cards' shadows reach past it.
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: parent.width
            spacing: Look.notificationListGap

            Repeater {
                model: list.groups

                Column {
                    id: group

                    required property var modelData
                    readonly property bool open: modelData.items.length > 1 && list.expanded[modelData.app] === true

                    width: column.width
                    spacing: Look.notificationListGap

                    // The open stack's header.
                    Item {
                        visible: group.open
                        width: parent.width
                        height: Look.notificationHeaderHeight

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.right: headerButtons.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: group.modelData.appName
                            elide: Text.ElideRight
                            color: Look.notificationHeaderInk
                            font: D.Tokens.title3Emphasized
                        }
                        Row {
                            id: headerButtons
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: WidgetMetrics.widgetButtonSpacing

                            Item {
                                width: lessLabel.implicitWidth + 2 * WidgetMetrics.widgetButtonPadding
                                height: WidgetMetrics.widgetButtonHeight

                                WidgetPlate {
                                    anchors.fill: parent
                                    radius: height / 2
                                    fill: WidgetMetrics.widgetButtonFill
                                    hairline: WidgetMetrics.widgetButtonHairline
                                    rimWidth: 0
                                    shadow: false
                                    maskInput: false
                                }
                                Text {
                                    id: lessLabel
                                    anchors.centerIn: parent
                                    text: "Show Less"
                                    color: WidgetMetrics.widgetButtonInk
                                    font: D.Tokens.subheadlineRegular
                                    opacity: lessTap.pressed ? 0.6 : 1
                                }
                                D.ActionArea {
                                    label: qsTr("Show less")
                                    id: lessTap
                                    onClicked: list.setExpanded(group.modelData.app, false)
                                }
                            }
                            Item {
                                width: WidgetMetrics.widgetButtonHeight
                                height: WidgetMetrics.widgetButtonHeight

                                WidgetPlate {
                                    anchors.fill: parent
                                    radius: height / 2
                                    fill: WidgetMetrics.widgetButtonFill
                                    hairline: WidgetMetrics.widgetButtonHairline
                                    rimWidth: 0
                                    shadow: false
                                    maskInput: false
                                }
                                D.Glyph {
                                    anchors.centerIn: parent
                                    width: 11
                                    height: 11
                                    name: "close"
                                    size: 11
                                    weight: Font.Medium
                                    color: WidgetMetrics.widgetButtonInk
                                    opacity: clearTap.pressed ? 0.6 : 1
                                }
                                D.ActionArea {
                                    label: qsTr("Clear notifications")
                                    id: clearTap
                                    onClicked: {
                                        list.setExpanded(group.modelData.app, false);
                                        notifications.dismissApp(group.modelData.app);
                                    }
                                }
                            }
                        }
                    }

                    // Open: every one of the app's notifications.
                    Repeater {
                        model: group.open ? group.modelData.items : []

                        NotificationCard {
                            required property var modelData
                            width: column.width
                            notification: modelData
                            now: list.now
                            onClicked: list.open(modelData)
                            onActed: key => {
                                notifications.activate(modelData.id, key, list.window);
                                list.opened();
                            }
                            onClosed: notifications.dismiss(modelData.id)
                        }
                    }

                    // Closed: the latest, with the edges of the next ones under it.
                    Item {
                        id: stack
                        visible: !group.open
                        width: parent.width
                        readonly property int under: Math.min(Look.notificationStackDepth, group.modelData.items.length - 1)
                        height: visible ? top.height + under * Look.notificationStackPeek : 0

                        Repeater {
                            model: stack.under

                            // Only the strip under the card above it shows.
                            Item {
                                id: edge
                                required property int index
                                readonly property int depth: index + 1
                                x: depth * Look.notificationStackInset
                                y: top.height + index * Look.notificationStackPeek
                                z: -depth
                                width: stack.width - 2 * x
                                height: Look.notificationStackPeek
                                clip: true
                                opacity: 1 - depth * Look.notificationStackFade

                                Glass {
                                    y: edge.height - height
                                    width: parent.width
                                    height: 3 * D.Tokens.notificationLooks.radius
                                    radius: D.Tokens.notificationLooks.radius
                                    shadow: false
                                }
                            }
                        }

                        NotificationCard {
                            id: top
                            width: parent.width
                            notification: group.modelData.items[0]
                            now: list.now
                            actionable: group.modelData.items.length === 1
                            onClicked: {
                                if (group.modelData.items.length > 1) {
                                    list.setExpanded(group.modelData.app, true);
                                } else {
                                    list.open(group.modelData.items[0]);
                                }
                            }
                            onActed: key => {
                                notifications.activate(group.modelData.items[0].id, key, list.window);
                                list.opened();
                            }
                            onClosed: {
                                if (group.modelData.items.length > 1) {
                                    notifications.dismissApp(group.modelData.app);
                                } else {
                                    notifications.dismiss(group.modelData.items[0].id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

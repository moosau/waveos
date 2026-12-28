import QtQuick
import WaveOS.Kit

// Notification Center + Widgets: large clock, month calendar, and grouped
// notification history supplied by waveos-fallback-shell's notification daemon.
Item {
    id: root

    width: 344
    implicitHeight: Math.min(700, col.implicitHeight + 28)
    height: implicitHeight

    property var now: new Date()
    readonly property var dayCells: buildDays(now)
    readonly property var notes: Notifications.notifications

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    GlassSurface {
        anchors.fill: parent
        tier: "floating"
        radius: KitTokens.radiusPopover
        shadowEnabled: true
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    function buildDays(d) {
        const y = d.getFullYear();
        const m = d.getMonth();
        const todayKey = d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate();
        const firstDow = new Date(y, m, 1).getDay();
        const cells = [];
        for (let i = 0; i < 42; ++i) {
            const dayDate = new Date(y, m, 1 - firstDow + i);
            const key = dayDate.getFullYear() + "-" + dayDate.getMonth() + "-" + dayDate.getDate();
            cells.push({
                day: dayDate.getDate(),
                inMonth: dayDate.getMonth() === m,
                today: key === todayKey
            });
        }
        return cells;
    }

    Column {
        id: col
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 12

        // Large clock header
        Row {
            width: parent.width

            Column {
                width: parent.width
                spacing: 0

                Text {
                    text: Qt.formatDateTime(root.now, "h:mm")
                    font.family: KitTokens.fontSans
                    font.pixelSize: 36
                    font.weight: Font.Bold
                    color: KitTokens.textPrimary
                }
                Text {
                    text: Qt.formatDateTime(root.now, "dddd, MMMM d")
                    font.family: KitTokens.fontSans
                    font.pixelSize: 13
                    color: KitTokens.textSecondary
                }
            }
        }

        // Calendar widget
        Rectangle {
            width: parent.width
            implicitHeight: calCol.implicitHeight + 20
            height: implicitHeight
            radius: 14
            color: KitTokens.bgControl
            border.width: 1
            border.color: KitTokens.borderHairline

            Column {
                id: calCol
                x: 10
                y: 10
                width: parent.width - 20
                spacing: 6

                Text {
                    text: Qt.formatDateTime(root.now, "MMMM yyyy")
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeHeadline
                    font.weight: Font.DemiBold
                    color: KitTokens.textPrimary
                }

                Row {
                    id: dowRow
                    width: parent.width
                    Repeater {
                        model: ["S", "M", "T", "W", "T", "F", "S"]
                        delegate: Text {
                            required property string modelData
                            width: dowRow.width / 7
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeCaption
                            font.weight: Font.DemiBold
                            color: KitTokens.textTertiary
                        }
                    }
                }

                Grid {
                    id: dayGrid
                    width: parent.width
                    columns: 7

                    Repeater {
                        model: root.dayCells
                        delegate: Item {
                            id: cellItem
                            required property var modelData
                            width: dayGrid.width / 7
                            height: 25

                            Rectangle {
                                visible: cellItem.modelData.today
                                anchors.centerIn: parent
                                width: 23
                                height: 23
                                radius: 11.5
                                color: KitTokens.accentPrimary
                            }

                            Text {
                                anchors.centerIn: parent
                                text: cellItem.modelData.day
                                font.family: KitTokens.fontSans
                                font.pixelSize: 12
                                font.weight: cellItem.modelData.today ? Font.DemiBold : Font.Normal
                                color: cellItem.modelData.today
                                    ? "#FFFFFF"
                                    : (cellItem.modelData.inMonth ? KitTokens.textPrimary : KitTokens.textTertiary)
                            }
                        }
                    }
                }
            }
        }

        // Notifications section header
        Row {
            width: parent.width

            Text {
                text: "Notifications"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeHeadline
                font.weight: Font.DemiBold
                color: KitTokens.textPrimary
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - clearBtn.width
            }

            Item {
                id: clearBtn
                visible: root.notes.length > 0
                width: clearText.implicitWidth + 16
                height: 24

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: clearMouse.containsMouse ? KitTokens.bgControlActive : KitTokens.bgControl
                }
                Text {
                    id: clearText
                    anchors.centerIn: parent
                    text: "Clear All"
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeSubheadline
                    font.weight: Font.Medium
                    color: KitTokens.textSecondary
                }
                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifications.clearAll()
                }
            }
        }

        // Empty state
        Rectangle {
            visible: root.notes.length === 0
            width: parent.width
            height: 78
            radius: 14
            color: KitTokens.bgControl
            border.width: 1
            border.color: KitTokens.borderHairline

            Column {
                anchors.centerIn: parent
                spacing: 6
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "doc"
                    size: 20
                    color: KitTokens.textTertiary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No Notifications"
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeBody
                    color: KitTokens.textSecondary
                }
            }
        }

        // Notification history list
        Flickable {
            visible: root.notes.length > 0
            width: parent.width
            height: Math.min(360, notesColumn.implicitHeight)
            contentHeight: notesColumn.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: notesColumn
                width: parent.width
                spacing: 8

                Repeater {
                    model: root.notes

                    delegate: Rectangle {
                        id: noteCard
                        required property var modelData
                        width: notesColumn.width
                        implicitHeight: noteCol.implicitHeight + 20
                        height: implicitHeight
                        radius: 14
                        color: KitTokens.bgControl
                        border.width: 1
                        border.color: KitTokens.borderHairline

                        Column {
                            id: noteCol
                            x: 10
                            y: 10
                            width: parent.width - 20
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 8

                                Image {
                                    width: 26
                                    height: 26
                                    sourceSize.width: 52
                                    sourceSize.height: 52
                                    source: "image://waveos/" + (noteCard.modelData.appIcon && noteCard.modelData.appIcon.length > 0
                                        ? noteCard.modelData.appIcon : "application-x-executable")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Column {
                                    width: parent.width - 26 - 8 - 22
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 0

                                    Text {
                                        width: parent.width
                                        text: noteCard.modelData.appName || "Notification"
                                        elide: Text.ElideRight
                                        font.family: KitTokens.fontSans
                                        font.pixelSize: KitTokens.typeSubheadline
                                        font.weight: Font.DemiBold
                                        color: KitTokens.textSecondary
                                    }
                                    Text {
                                        width: parent.width
                                        text: noteCard.modelData.time || ""
                                        font.family: KitTokens.fontSans
                                        font.pixelSize: KitTokens.typeCaption
                                        color: KitTokens.textTertiary
                                    }
                                }

                                BarIconButton {
                                    icon: "close"
                                    iconSize: 10
                                    implicitWidth: 22
                                    onClicked: Notifications.dismissNotification(noteCard.modelData.id)
                                }
                            }

                            Text {
                                width: parent.width
                                text: noteCard.modelData.summary || ""
                                wrapMode: Text.Wrap
                                font.family: KitTokens.fontSans
                                font.pixelSize: KitTokens.typeBody
                                font.weight: Font.DemiBold
                                color: KitTokens.textPrimary
                            }

                            Text {
                                visible: (noteCard.modelData.body || "").length > 0
                                width: parent.width
                                text: noteCard.modelData.body || ""
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                font.family: KitTokens.fontSans
                                font.pixelSize: KitTokens.typeBody
                                color: KitTokens.textSecondary
                            }
                        }
                    }
                }
            }
        }
    }
}

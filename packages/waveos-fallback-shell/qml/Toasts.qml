import QtQuick
import WaveOS.Kit

// Notification toast stack in the top-right corner. Each banner displays for
// its expiry window while remaining available in Notification Center.
Item {
    id: root

    width: 440
    height: Math.max(1, col.implicitHeight + 72)

    readonly property var toasts: Notifications.toasts

    function syncWindow() {
        const h = Math.ceil(col.implicitHeight + 72);
        if (root.toasts.length === 0 || Notifications.dnd) {
            WindowBridge.hideWindow("toasts");
            return;
        }
        WindowBridge.resizeWindow("toasts", 440, Math.max(1, h));
        WindowBridge.showWindow("toasts");
        const rects = [];
        for (let i = 0; i < col.children.length; ++i) {
            const child = col.children[i];
            if (child.height > 1)
                rects.push([84, 40 + child.y, 336, child.height, 16]);
        }
        WindowBridge.setBlurRegion("toasts", rects);
    }

    Timer {
        id: resyncTimer
        interval: 80
        repeat: false
        onTriggered: root.syncWindow()
    }

    Connections {
        target: Notifications
        function onToastsChanged() {
            Qt.callLater(root.syncWindow);
            resyncTimer.restart();
        }
        function onDndChanged() {
            Qt.callLater(root.syncWindow);
            resyncTimer.restart();
        }
    }

    Component.onCompleted: {
        Qt.callLater(syncWindow);
        resyncTimer.restart();
    }

    Column {
        id: col
        x: 84
        y: 40
        width: 336
        spacing: 8

        Repeater {
            model: root.toasts

            delegate: Item {
                id: toast
                required property var modelData

                width: col.width
                height: cardCol.implicitHeight + 20

                GlassSurface {
                    anchors.fill: parent
                    tier: "floating"
                    radius: 16
                    shadowEnabled: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifications.dismissToast(toast.modelData.id)
                }

                Column {
                    id: cardCol
                    x: 12
                    y: 10
                    width: parent.width - 24
                    spacing: 3

                    Row {
                        width: parent.width
                        spacing: 8

                        Image {
                            width: 24
                            height: 24
                            sourceSize.width: 48
                            sourceSize.height: 48
                            source: "image://waveos/" + (toast.modelData.appIcon && toast.modelData.appIcon.length > 0
                                ? toast.modelData.appIcon : "application-x-executable")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            width: parent.width - 24 - 8 - 24 - 8 - timeText.implicitWidth
                            anchors.verticalCenter: parent.verticalCenter
                            text: toast.modelData.appName || "Notification"
                            elide: Text.ElideRight
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeSubheadline
                            font.weight: Font.DemiBold
                            color: KitTokens.textSecondary
                        }

                        Text {
                            id: timeText
                            anchors.verticalCenter: parent.verticalCenter
                            text: toast.modelData.time || ""
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeCaption
                            color: KitTokens.textTertiary
                        }

                        Item {
                            width: 24
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: closeMouse.containsMouse ? KitTokens.bgControlActive : "transparent"
                            }
                            Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 9
                                color: KitTokens.textSecondary
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifications.dismissToast(toast.modelData.id)
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: toast.modelData.summary || ""
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeBody
                        font.weight: Font.DemiBold
                        color: KitTokens.textPrimary
                    }

                    Text {
                        visible: (toast.modelData.body || "").length > 0
                        width: parent.width
                        text: toast.modelData.body || ""
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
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

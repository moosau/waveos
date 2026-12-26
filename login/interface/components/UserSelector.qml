import QtQuick

// The accounts on this machine, one row each: picture, then name.
Item {
    id: selector

    signal userChosen(userIndex: int)

    property bool shown: true
    // The row the keyboard is on.
    property int highlighted: Math.max(0, userModel.lastIndex)
    // The arrow keys are in use, so that row is shown; moving the pointer hands the
    // highlight back to it.
    property bool usingKeyboard: false
    // The row whose picture is away in the login area, or on its way there or back.
    property int absentAvatar: -1

    readonly property real avatarSize: Config.userListAvatarSize * Config.generalScale
    readonly property real rowPadding: Config.userListRowPadding * Config.generalScale

    implicitWidth: rows.implicitWidth
    implicitHeight: rows.implicitHeight

    function moveHighlight(step) {
        const count = userModel.rowCount();
        if (count > 0)
            highlighted = (highlighted + step + count) % count;
        usingKeyboard = true;
    }

    // Where a row's picture rests, in this item's coordinates. Read from the layout, not
    // from the picture itself, so the answer is the same while the row is still arriving.
    function avatarRect(index) {
        const row = repeater.itemAt(index);
        return row ? Qt.rect(rows.x + row.x, rows.y + row.y + selector.rowPadding, selector.avatarSize, selector.avatarSize) : Qt.rect(0, 0, 0, 0);
    }

    Column {
        id: rows
        spacing: Config.userListSpacing * Config.generalScale

        Repeater {
            id: repeater
            model: userModel

            delegate: Reveal {
                id: row

                required property int index
                required property string name
                required property string realName
                required property string icon

                shown: selector.shown
                enterDelay: index * Config.motionStagger

                Item {
                    implicitWidth: label.x + label.implicitWidth
                    implicitHeight: selector.avatarSize + selector.rowPadding * 2

                    Rectangle {
                        anchors {
                            fill: parent
                            leftMargin: -selector.rowPadding
                            rightMargin: -selector.rowPadding * 2
                        }
                        radius: height / 2
                        color: Config.userListHoverColor
                        opacity: pointer.containsMouse || (selector.usingKeyboard && row.index === selector.highlighted) ? Config.userListHoverOpacity : 0

                        Behavior on opacity {
                            enabled: Config.enableAnimations
                            NumberAnimation {
                                duration: Config.motionHover
                            }
                        }
                    }

                    Avatar {
                        id: avatar
                        y: selector.rowPadding
                        width: selector.avatarSize
                        height: selector.avatarSize
                        source: row.icon
                        username: row.name
                        opacity: row.index === selector.absentAvatar ? 0 : 1
                    }

                    WallpaperText {
                        id: label
                        x: selector.avatarSize + Config.userListNameSpacing * Config.generalScale
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.realName || row.name
                        color: Config.userListColor
                        font.family: Config.userListFontFamily
                        font.pixelSize: Config.userListFontSize * Config.generalScale
                        font.weight: Config.userListFontWeight
                    }

                    MouseArea {
                        id: pointer
                        anchors {
                            fill: parent
                            leftMargin: -selector.rowPadding
                            rightMargin: -selector.rowPadding * 2
                        }
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: selector.usingKeyboard = false
                        onClicked: selector.userChosen(row.index)
                    }
                }
            }
        }
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Up) {
            moveHighlight(-1);
        } else if (event.key === Qt.Key_Down) {
            moveHighlight(1);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (userModel.rowCount() > 0)
                userChosen(highlighted);
        } else {
            event.accepted = false;
            return;
        }
        event.accepted = true;
    }
}

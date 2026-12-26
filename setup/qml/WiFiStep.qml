import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSetup

// Wi-Fi: the networks in reach in a box, each
// with a lock if it wants a password and how strong it is, the one joined ticked; pressed,
// a network is joined, after its password is asked for in a sheet if it wants one not kept
// yet. Other Network… joins one that does not show itself. The networks are the system's
// network service's, through the same Network that the menu bar and Settings > Wi-Fi use.
// A computer with no Wi-Fi is told so, and whether its cable has it on the internet.
Step {
    id: step

    // Showing: the list is looked for afresh while it is.
    property bool shown: false

    readonly property bool live: network.wifiPresent && network.wifiOn && network.networkingOn
    // The networks in reach, not those kept that are away.
    readonly property var inReach: live ? network.networks.filter(entry => !entry.away) : []

    icon: "qrc:/symbols/wifi.svg"
    title: "Select Your Wi-Fi Network"
    subtitle: !network.wifiPresent
        ? (network.wired ? "This computer has no Wi-Fi. It is connected to the internet with a cable, so there is nothing to choose here."
                         : "This computer has no Wi-Fi. Connect it to the internet with a cable, or continue without a connection.")
        : !network.networkingOn ? "Networking is turned off. You can turn it on later in Settings > Network."
        : !network.wifiOn ? "Wi-Fi is turned off. Turn it on to choose a network."
        : "Choose a network to connect this computer to the internet."

    Timer {
        interval: 10000
        running: step.shown && step.live
        repeat: true
        triggeredOnStart: true
        onTriggered: network.search()
    }

    // What went wrong the last time, and with which network: shown under its name.
    property string troubleName: ""
    property string troubleText: ""
    function join(name, secure, known, joined) {
        if (joined || network.joining === name) {
            return;
        }
        if (secure && !known) {
            password.ask(name, "", false);
        } else {
            troubleName = "";
            network.join(name);
        }
    }
    Connections {
        target: network
        function onJoined(name) {
            if (step.troubleName === name) {
                step.troubleName = "";
            }
            if (password.opened && password.name === name) {
                password.close();
            }
        }
        function onJoinFailed(name, passwordWanted, why) {
            step.troubleName = name;
            step.troubleText = passwordWanted ? "That password was not accepted." : "Could not join this network.";
            if (passwordWanted || password.opened) {
                password.ask(name, step.troubleText, password.hidden);
            }
        }
    }

    // Turning Wi-Fi on, where it is off.
    PushButton {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: network.wifiPresent && network.networkingOn && !network.wifiOn
        controlSize: Design.Large
        text: "Turn Wi-Fi On"
        focusPolicy: Qt.NoFocus
        windowActive: true
        onClicked: network.wifiOn = true
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, Look.columnWidth)
        visible: step.live
        spacing: Look.mapGap

        // The box of networks, as the kit's form groups are filled and rounded.
        Rectangle {
            width: parent.width
            height: Look.networkListHeight
            radius: Tokens.formLooks.groupRadius
            color: Tokens.colors[Tokens.formLooks.groupFill[0]]
            clip: true

            Text {
                anchors.centerIn: parent
                visible: step.inReach.length === 0
                text: "Looking for networks…"
                color: Tokens.colors.labelsSecondary
                font: Tokens.bodyRegular
            }

            ListView {
                id: list
                anchors.fill: parent
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                model: step.inReach
                boundsBehavior: Flickable.StopAtBounds
                T.ScrollBar.vertical: ScrollBar {}

                delegate: T.ItemDelegate {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool joining: network.joining === modelData.name
                    readonly property string trouble: joining ? "Joining…" : step.troubleName === modelData.name ? step.troubleText : ""

                    width: ListView.view.width
                    height: Look.networkRowHeight + (trouble !== "" ? Tokens.formLooks.subtitleFont.lineHeight : 0)
                    focusPolicy: Qt.NoFocus
                    onClicked: step.join(modelData.name, modelData.secure, modelData.known, modelData.joined)

                    background: Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        radius: 6
                        color: Tokens.colors.labelsPrimary
                        opacity: row.down ? 0.08 : row.hovered ? 0.04 : 0
                    }
                    contentItem: Item {
                        // The tick before the one joined.
                        Glyph {
                            x: Look.networkInset - width / 2 + 6
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.modelData.joined
                            name: "check"
                            size: 12
                            color: Tokens.colors.labelsPrimary
                        }
                        Column {
                            x: Look.networkInset + 18
                            anchors.verticalCenter: parent.verticalCenter
                            width: signs.x - x - 8

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: row.modelData.name
                                color: Tokens.colors.labelsPrimary
                                font.pixelSize: Tokens.formLooks.titleFont.size
                                font.weight: Tokens.formLooks.titleFont.weight
                            }
                            Text {
                                visible: row.trouble !== ""
                                width: parent.width
                                elide: Text.ElideRight
                                text: row.trouble
                                color: Tokens.colors.labelsSecondary
                                font.pixelSize: Tokens.formLooks.subtitleFont.size
                                font.weight: Tokens.formLooks.subtitleFont.weight
                            }
                        }
                        Row {
                            id: signs
                            anchors.right: parent.right
                            anchors.rightMargin: Look.networkInset
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            SymbolIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.modelData.secure
                                source: "qrc:/symbols/lock.svg"
                                size: Look.networkSigns - 3
                                color: Tokens.colors.labelsPrimary
                            }
                            SymbolIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                source: "image://icon/" + network.strengthIcon(row.modelData.strength)
                                size: Look.networkSigns
                                color: Tokens.colors.labelsPrimary
                            }
                        }
                        // The hairline under the row, unless it is the last.
                        Rectangle {
                            anchors.bottom: parent.bottom
                            x: Look.networkInset + 18
                            width: parent.width - x - Look.networkInset
                            height: Tokens.formLooks.dividerWidth
                            visible: row.index < list.count - 1
                            color: Tokens.colors[Tokens.formLooks.divider[0]]
                        }
                    }
                }
            }
        }

        // Joining one that does not show itself, at the right under the list, as Settings
        // has it.
        PushButton {
            anchors.right: parent.right
            text: "Other Network…"
            focusPolicy: Qt.NoFocus
            windowActive: true
            onClicked: password.ask("", "", true)
        }
    }

    // The password of a network, or, for one that does not show itself, its name and
    // password: the kit's sheet.
    Sheet {
        id: password

        property string name: ""
        property string trouble: ""
        property bool hidden: false

        function ask(name, trouble, hidden) {
            password.name = name;
            password.trouble = trouble;
            password.hidden = hidden;
            open();
            if (hidden && name === "") {
                nameField.forceActiveFocus();
            } else {
                passwordField.selectAll();
                passwordField.forceActiveFocus();
            }
        }
        function submit() {
            const name = hidden ? nameField.text.trim() : password.name;
            if (name.length === 0 || network.joining.length > 0 || (!hidden && passwordField.text.length === 0)) {
                return;
            }
            password.name = name;
            step.troubleName = "";
            trouble = "";
            if (hidden) {
                network.joinHidden(name, passwordField.text);
            } else {
                network.join(name, passwordField.text);
            }
        }

        parent: T.Overlay.overlay
        width: Look.passwordSheetWidth
        onClosed: {
            nameField.clear();
            passwordField.clear();
        }

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                text: password.hidden ? "Join a Wi-Fi network by its name." : "The Wi-Fi network “" + password.name + "” wants a password."
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
                wrapMode: Text.Wrap
            }
            Text {
                visible: password.trouble !== ""
                width: parent.width
                text: password.trouble
                color: Tokens.colors.accentsRed
                font: Tokens.subheadlineRegular
                wrapMode: Text.Wrap
            }
            TextField {
                id: nameField
                visible: password.hidden
                width: parent.width
                placeholderText: "Network Name"
                windowActive: true
                onAccepted: passwordField.forceActiveFocus()
            }
            TextField {
                id: passwordField
                width: parent.width
                placeholderText: password.hidden ? "Password (if it has one)" : "Password"
                enabled: network.joining.length === 0
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots);
                // the words asking for it in the usual face.
                font.family: text.length > 0 ? "WaveOS Password Dots" : nameField.font.family
                windowActive: true
                onAccepted: password.submit()
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing

                PushButton {
                    text: "Cancel"
                    windowActive: true
                    onClicked: password.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    enabled: network.joining.length === 0 && (password.hidden ? nameField.text.trim().length > 0 : passwordField.text.length > 0)
                    text: network.joining.length > 0 ? "Joining…" : "Join"
                    windowActive: true
                    onClicked: password.submit()
                }
            }
        }
    }
}

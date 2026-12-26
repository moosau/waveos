import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Wi-Fi, as WaveOS lays it out: a box at the top with Wi-Fi's icon, what it is for and
// its switch, and under them the network joined, how it is doing and its Details…; then
// the networks in reach that are kept (Known Networks, a tick by the one joined) and the
// others (Other Networks), each with a lock if it wants a password, how strong it is, and
// a ··· menu of what can be done with it; Other… to join one by its name; and a personal
// hotspot. Pressed, a network is joined.
Pane {
    id: pane
    title: "Wi-Fi"

    readonly property bool live: network.wifiPresent && network.wifiOn && network.networkingOn

    // The list is looked for afresh while the pane is open; what is in reach changes.
    Timer {
        interval: 10000
        running: pane.visible && pane.live
        repeat: true
        triggeredOnStart: true
        onTriggered: network.search()
    }

    // The networks shown, the kept ones and the others, each kept in step with those in
    // reach one at a time, so that a row whose menu is open stays as it is while the
    // others come and go around it.
    ListModel {
        id: knownShown
    }
    ListModel {
        id: otherShown
    }
    function follow() {
        const reach = pane.live ? network.networks : [];
        keepInStep(knownShown, reach.filter(entry => entry.known));
        keepInStep(otherShown, reach.filter(entry => !entry.known));
    }
    function keepInStep(shown, reach) {
        for (let i = 0; i < reach.length; i++) {
            let at = -1;
            for (let j = i; j < shown.count; j++) {
                if (shown.get(j).name === reach[i].name) {
                    at = j;
                    break;
                }
            }
            if (at < 0) {
                shown.insert(i, reach[i]);
            } else {
                if (at !== i) {
                    shown.move(at, i, 1);
                }
                shown.set(i, reach[i]);
            }
        }
        if (shown.count > reach.length) {
            shown.remove(reach.length, shown.count - reach.length);
        }
    }
    Connections {
        target: network
        function onChanged() {
            pane.follow();
        }
    }
    onLiveChanged: follow()
    Component.onCompleted: follow()

    // The network joined, if it is in the list: for the row under the switch.
    readonly property var joined: {
        const reach = pane.live ? network.networks : [];
        return reach.find(entry => entry.joined) || null;
    }

    // Joining a network from the list: one that wants a password not kept yet asks for it
    // first, in a sheet. What went wrong the last time, and with which network, shows
    // under its name.
    property string troubleName: ""
    property string troubleText: ""
    function join(name, secure, known, joined) {
        if (joined || network.joining === name) {
            return;
        }
        if (secure && !known) {
            passwordSheet.ask(name, "");
        } else {
            troubleName = "";
            network.join(name);
        }
    }
    Connections {
        target: network
        function onJoined(name) {
            if (pane.troubleName === name) {
                pane.troubleName = "";
            }
            if (passwordSheet.opened && passwordSheet.name === name) {
                passwordSheet.close();
            }
            if (other.opened) {
                other.close();
            }
        }
        function onJoinFailed(name, passwordWanted, why) {
            pane.troubleName = name;
            pane.troubleText = passwordWanted ? "That password was not accepted." : "Could not join this network.";
            if (passwordWanted) {
                passwordSheet.ask(name, pane.troubleText);
            }
        }
    }

    Group {
        PaneHeader {
            title: "Wi-Fi"
            description: network.wifiPresent
                ? "Set up Wi-Fi to wirelessly connect this computer to the internet. Turn on Wi-Fi, then choose a network to join."
                : "This computer has no Wi-Fi."
            iconSource: "qrc:/symbols/wifi.svg"

            // With no Wi-Fi it stays, off and greyed, as WaveOS keeps it.
            Switch {
                controlSize: Look.headerSwitchSize
                enabled: network.wifiPresent && network.networkingOn
                checked: network.wifiPresent && network.wifiOn && network.networkingOn
                onToggled: network.wifiOn = checked
            }
        }
        // The network joined: its name, a green dot and Connected under it, its lock and
        // strength, and Details….
        Setting {
            visible: pane.live && network.wifiName.length > 0
            title: network.wifiName
            status: "on"
            statusText: "Connected"

            Row {
                spacing: Look.joinedSpacing

                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pane.joined !== null && pane.joined.secure
                    source: "image://icon/object-locked-symbolic"
                    color: Tokens.colors.labelsPrimary
                }
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pane.joined !== null
                    source: "image://icon/" + network.strengthIcon(pane.joined ? pane.joined.strength : 0)
                }
                PushButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Details…"
                    onClicked: details.open()
                }
            }
        }
    }
    Note {
        visible: network.wifiPresent && !network.networkingOn
        text: "Networking is turned off. Turn it on in Network to use Wi-Fi."
    }

    // A network in reach: room for a tick before its name, its name (and how joining it
    // went, under it), and at the end its lock, its strength and its ··· menu. Measured
    // from the Wi-Fi lists: 45 high, a known one 40, the name 41 in from the box's edge,
    // the tick before it.
    component NetworkRow: Item {
        id: row
        required property string name
        required property int strength
        required property bool secure
        required property bool known
        required property bool joined
        readonly property bool joining: network.joining === name
        readonly property string trouble: joining ? "Joining…" : pane.troubleName === name ? pane.troubleText : ""
        readonly property var form: Tokens.formLooks

        width: parent ? parent.width : 0
        height: trouble !== "" ? Look.rowHeightDetail : known ? Look.rowHeightKnownNetwork : Look.rowHeightNetwork

        TapHandler {
            onTapped: pane.join(row.name, row.secure, row.known, row.joined)
        }

        Text {
            x: Look.networkTickInset - row.form.groupPadding[3]
            anchors.verticalCenter: parent.verticalCenter
            visible: row.joined
            text: "✓"
            color: Tokens.colors.labelsPrimary
            font: Tokens.headlineRegular
        }
        Column {
            x: Look.networkNameInset - row.form.groupPadding[3]
            anchors.verticalCenter: parent.verticalCenter
            width: trailing.x - x - row.form.rowSpacing
            spacing: row.form.titleSpacing

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: row.name
                color: Tokens.colors.labelsPrimary
                font.pixelSize: row.form.titleFont.size
                font.weight: row.form.titleFont.weight
            }
            Text {
                visible: row.trouble !== ""
                width: parent.width
                elide: Text.ElideRight
                text: row.trouble
                color: Tokens.colors.labelsSecondary
                font.pixelSize: row.form.subtitleFont.size
                font.weight: row.form.subtitleFont.weight
            }
        }
        Row {
            id: trailing
            anchors.right: parent.right
            anchors.rightMargin: Look.networkEnd
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.networkSpacing

            SymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.secure
                source: "image://icon/object-locked-symbolic"
                color: Tokens.colors.labelsPrimary
            }
            SymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                source: "image://icon/" + network.strengthIcon(row.strength)
            }
            TrailingAccessory {
                anchors.verticalCenter: parent.verticalCenter
                kind: TrailingAccessory.More
                onClicked: actions.popup()
            }
        }
        Menu {
            id: actions
            MenuItem {
                visible: !row.joined
                height: visible ? implicitHeight : 0
                text: "Join"
                onTriggered: pane.join(row.name, row.secure, row.known, row.joined)
            }
            MenuItem {
                visible: row.joined
                height: visible ? implicitHeight : 0
                text: "Disconnect"
                onTriggered: network.leave()
            }
            MenuItem {
                visible: row.known
                height: visible ? implicitHeight : 0
                text: "Forget This Network"
                onTriggered: network.forget(row.name)
            }
        }

        // The hairline under the row, unless it is the box's last.
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: row.form.dividerWidth
            visible: !row.Positioner.isLastItem
            color: Tokens.colors[row.form.divider[0]]
            opacity: row.form.divider[1]
        }
    }

    Group {
        visible: pane.live && knownShown.count > 0
        title: knownShown.count === 1 ? "Known Network" : "Known Networks"

        Repeater {
            model: knownShown
            delegate: NetworkRow {}
        }
    }

    Group {
        visible: pane.live
        title: "Other Networks"

        Setting {
            visible: otherShown.count === 0
            title: network.hotspotOn ? "The personal hotspot is on." : "Looking for networks…"
        }
        Repeater {
            model: otherShown
            delegate: NetworkRow {}
        }
    }

    // Other… under the lists, at their right, as WaveOS has it.
    Item {
        visible: pane.live
        width: parent.width
        height: otherButton.height

        PushButton {
            id: otherButton
            anchors.right: parent.right
            text: "Other…"
            onClicked: other.open()
        }
    }

    Group {
        visible: pane.live

        Setting {
            title: "Personal Hotspot"
            subtitle: "Share this computer's connection with nearby devices over Wi-Fi."
            Switch {
                controlSize: Look.switchSize
                checked: network.hotspotOn
                onToggled: network.hotspotOn = checked
            }
        }
        Setting {
            visible: network.hotspotOn && network.hotspotPassword.length > 0
            title: network.hotspotName
            value: network.hotspotPassword
        }
    }

    // What the network joined is: its address and its router, and what can be done with
    // it. The kit's sheet.
    Sheet {
        id: details

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                text: network.wifiName
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
                wrapMode: Text.Wrap
            }
            Group {
                Setting {
                    title: "IP Address"
                    value: network.address.length > 0 ? network.address : "—"
                }
                Setting {
                    title: "Router"
                    value: network.gateway.length > 0 ? network.gateway : "—"
                }
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing

                PushButton {
                    text: "Forget This Network"
                    onClicked: {
                        network.forget(network.wifiName);
                        details.close();
                    }
                }
                PushButton {
                    text: "Disconnect"
                    onClicked: {
                        network.leave();
                        details.close();
                    }
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "OK"
                    onClicked: details.close()
                }
            }
        }
    }

    // The password of a network from the list, when it is wanted: the kit's sheet.
    Sheet {
        id: passwordSheet

        property string name: ""
        property string trouble: ""

        function ask(name, trouble) {
            passwordSheet.name = name;
            passwordSheet.trouble = trouble;
            open();
            passwordField.selectAll();
            passwordField.forceActiveFocus();
        }
        function submit() {
            if (passwordField.text.length > 0 && network.joining.length === 0) {
                pane.troubleName = "";
                trouble = "";
                network.join(name, passwordField.text);
            }
        }

        parent: T.Overlay.overlay
        width: Look.chooserWidth
        onClosed: passwordField.clear()

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                text: "The Wi-Fi network “" + passwordSheet.name + "” wants a password."
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
                wrapMode: Text.Wrap
            }
            Text {
                visible: passwordSheet.trouble !== ""
                width: parent.width
                text: passwordSheet.trouble
                color: Tokens.colors.accentsRed
                font: Tokens.subheadlineRegular
                wrapMode: Text.Wrap
            }
            TextField {
                id: passwordField
                width: parent.width
                placeholderText: "Password"
                enabled: network.joining !== passwordSheet.name
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots).
                font.family: "WaveOS Password Dots"
                onAccepted: passwordSheet.submit()
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing

                PushButton {
                    text: "Cancel"
                    onClicked: passwordSheet.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    enabled: passwordField.text.length > 0 && network.joining.length === 0
                    text: network.joining === passwordSheet.name ? "Joining…" : "Join"
                    onClicked: passwordSheet.submit()
                }
            }
        }
    }

    // Join a network by its name (Other…): the kit's sheet.
    Sheet {
        id: other

        parent: T.Overlay.overlay
        width: Look.chooserWidth
        onOpened: otherName.forceActiveFocus()
        onClosed: {
            otherName.clear();
            otherPassword.clear();
        }

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                text: "Join a Wi-Fi network by its name."
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
                wrapMode: Text.Wrap
            }
            Group {
                Setting {
                    title: "Name"
                    TextField {
                        id: otherName
                        width: Look.fieldWidth
                    }
                }
                Setting {
                    title: "Password"
                    TextField {
                        id: otherPassword
                        width: Look.fieldWidth
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        // The dot, from the font the system keeps for it (system/password-dots).
                        font.family: "WaveOS Password Dots"
                    }
                }
                Setting {
                    title: "Hidden network"
                    Switch {
                        id: otherHidden
                        controlSize: Look.switchSize
                        checked: true
                    }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing

                PushButton {
                    text: "Cancel"
                    onClicked: other.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    enabled: otherName.text.trim().length > 0 && network.joining.length === 0
                    text: network.joining.length > 0 ? "Joining…" : "Join"
                    onClicked: {
                        const name = otherName.text.trim();
                        if (otherHidden.checked) {
                            network.joinHidden(name, otherPassword.text);
                        } else {
                            network.join(name, otherPassword.text);
                        }
                    }
                }
            }
        }
    }
}

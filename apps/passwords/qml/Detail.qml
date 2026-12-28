pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPasswords

// The entry chosen, as Passwords shows it: a grey card with its letter tile and name at the
// top and its User Name, Password, Verification Code, Website, Modified and Notes in rows;
// under it a second card with what Security found (No Issues Found, a reused or a weak
// password). Edit makes the rows fields, adds Set Up Verification Code and Delete Password,
// and Done saves. A deleted entry has Recover and Delete; a Wi-Fi network its name, password
// and security.
Item {
    id: detail

    required property var host
    property var entry: null
    property bool wifi: false

    readonly property bool editing: host.editing
    readonly property bool deleted: entry !== null && !wifi && entry.deleted > 0
    // A code being set up while editing: what was typed, and whether it is one.
    property string newCode: ""
    property bool settingUpCode: false
    property bool codeRemoved: false
    readonly property string codeTyped: setupField.text.trim()
    readonly property string codeLinkTyped: codeTyped === "" ? "" : Keyring.codeLink(codeTyped, titleField.text, userRow.text)

    function startEditing() {
        titleField.text = entry.title;
        userRow.startEditing();
        passwordRow.startEditing();
        websiteRow.startEditing();
        notesRow.startEditing();
        setupField.text = "";
        settingUpCode = false;
        codeRemoved = false;
    }
    function commit() {
        if (!entry || !editing)
            return;
        const values = {
            path: entry.path, title: titleField.text, user: userRow.text,
            password: passwordRow.text, website: websiteRow.text, notes: notesRow.text
        };
        if (settingUpCode && codeLinkTyped !== "")
            values.verificationCode = codeLinkTyped;
        else if (codeRemoved)
            values.verificationCode = "";
        Keyring.save(values, path => {
            if (path !== "" && detail.entry && detail.entry.path === path)
                detail.host.editing = false;
        });
    }
    onEditingChanged: if (editing && entry) startEditing()

    Keys.onEscapePressed: host.editing = false

    // Nothing chosen.
    Text {
        anchors.centerIn: parent
        visible: detail.entry === null
        text: "No Item Selected"
        color: Tokens.colors.labelsTertiary
        font.pixelSize: Tokens.title2Regular.pixelSize
        font.weight: Font.DemiBold
    }

    Flickable {
        id: flick
        visible: detail.entry !== null
        y: Look.cardTop
        width: parent.width
        height: parent.height - y
        contentHeight: cards.height + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: cards
            x: Look.cardLeft
            width: Math.max(0, detail.width - Look.cardLeft - Look.cardRight)
            spacing: Look.cardGap

            Card {
                width: parent.width

                // The letter tile and the name.
                Item {
                    width: parent.width
                    height: Look.heroBottom

                    Monogram {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.heroIconTop
                        size: Look.heroIcon
                        radius: Look.heroIconRadius
                        title: detail.entry ? (detail.wifi ? detail.entry.ssid : detail.entry.title) : ""
                        wifi: detail.wifi
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.heroTitleCentre - height / 2
                        width: Math.min(implicitWidth, parent.width - 40)
                        elide: Text.ElideRight
                        visible: !detail.editing
                        text: detail.entry ? (detail.wifi ? detail.entry.ssid : detail.entry.title) : ""
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.title1Emphasized
                    }
                    TextField {
                        id: titleField
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.heroTitleCentre - height / 2
                        width: Math.min(280, parent.width - 40)
                        visible: detail.editing
                        horizontalAlignment: TextInput.AlignHCenter
                        placeholderText: "Title"
                        font.pixelSize: Tokens.title2Regular.pixelSize
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        x: Look.detailInsetLeft
                        anchors.bottom: parent.bottom
                        width: parent.width - Look.detailInsetLeft - Look.detailInsetRight
                        height: 1
                        color: Tokens.colors.separatorVibrant
                        opacity: Look.rowLine
                    }
                }

                // A Wi-Fi network's.
                DetailRow {
                    width: parent.width
                    visible: detail.wifi
                    label: "Network Name"
                    value: detail.wifi && detail.entry ? detail.entry.ssid : ""
                }
                DetailRow {
                    width: parent.width
                    visible: detail.wifi
                    label: "Password"
                    secret: true
                    value: detail.wifi && detail.entry ? detail.entry.password : ""
                }
                DetailRow {
                    width: parent.width
                    visible: detail.wifi
                    label: "Security"
                    copyable: false
                    last: true
                    value: detail.wifi && detail.entry ? detail.entry.security : ""
                }

                // An entry's.
                DetailRow {
                    id: userRow
                    width: parent.width
                    visible: !detail.wifi
                    label: "User Name"
                    placeholder: "User Name"
                    editing: detail.editing
                    value: !detail.wifi && detail.entry ? detail.entry.user : ""
                }
                DetailRow {
                    id: passwordRow
                    width: parent.width
                    visible: !detail.wifi
                    label: "Password"
                    placeholder: "Password"
                    secret: true
                    editing: detail.editing
                    value: !detail.wifi && detail.entry ? detail.entry.password : ""
                }
                // The code, live; or, while editing, its setting up and taking away.
                DetailRow {
                    width: parent.width
                    visible: !detail.wifi && detail.entry !== null
                             && (detail.entry.code !== "" && !detail.codeRemoved || detail.editing)
                    label: "Verification Code"
                    copyable: false

                    CodeView {
                        visible: !detail.editing
                        link: !detail.wifi && detail.entry ? detail.entry.code : ""
                    }
                    PushButton {
                        visible: detail.editing && !detail.settingUpCode
                        controlSize: Design.Small
                        text: !detail.wifi && detail.entry && detail.entry.code !== "" && !detail.codeRemoved ? "Delete Code" : "Set Up Verification Code…"
                        onClicked: {
                            if (detail.entry.code !== "" && !detail.codeRemoved) {
                                detail.codeRemoved = true;
                            } else {
                                detail.settingUpCode = true;
                                setupField.forceActiveFocus();
                            }
                        }
                    }
                    TextField {
                        id: setupField
                        visible: detail.editing && detail.settingUpCode
                        width: 240
                        placeholderText: "Setup key or otpauth:// link"
                        font.family: "Noto Sans Mono"
                    }
                }
                Text {
                    x: Look.detailInsetLeft
                    width: parent.width - 2 * Look.detailInsetLeft
                    visible: detail.editing && detail.settingUpCode
                    bottomPadding: 8
                    wrapMode: Text.WordWrap
                    color: detail.codeTyped !== "" && detail.codeLinkTyped === "" ? Tokens.colors.accentsRed : Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.caption
                    text: detail.codeTyped !== "" && detail.codeLinkTyped === ""
                          ? "This isn't a setup key. A setup key is a string of letters A to Z and digits 2 to 7, or a link starting otpauth://."
                          : detail.codeLinkTyped !== "" ? "Code now: " + Keyring.codeAt(detail.codeLinkTyped, Date.now())
                          : "Enter the setup key the website gives when you turn on two-factor authentication, or paste its otpauth:// link."
                }
                DetailRow {
                    id: websiteRow
                    width: parent.width
                    visible: !detail.wifi
                    label: "Website"
                    placeholder: "example.com"
                    editing: detail.editing
                    value: !detail.wifi && detail.entry ? detail.entry.website : ""
                }
                DetailRow {
                    width: parent.width
                    visible: !detail.wifi && !detail.editing && detail.entry !== null && detail.entry.modified > 0
                    label: "Modified"
                    copyable: false
                    value: !detail.wifi && detail.entry && detail.entry.modified > 0
                           ? new Date(detail.entry.modified).toLocaleDateString(Qt.locale(), "MMM d, yyyy") : ""
                }
                DetailRow {
                    id: notesRow
                    width: parent.width
                    visible: !detail.wifi
                    label: "Notes"
                    placeholder: "Notes"
                    last: true
                    editing: detail.editing
                    value: !detail.wifi && detail.entry ? detail.entry.notes : ""
                }
            }

            // What Security found.
            Card {
                width: parent.width
                visible: !detail.wifi && detail.entry !== null && !detail.deleted && !detail.editing
                         && (detail.entry.website !== "" || detail.entry.user !== "")

                Item {
                    width: parent.width
                    height: issue.implicitHeight + 2 * Look.issuePadding

                    SymbolIcon {
                        x: Look.issueSymbolCentre - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        size: Look.issueSymbol
                        source: Look.sym(detail.issue ? "warning" : "shield")
                        color: detail.issue ? Tokens.colors.accentsOrange : Tokens.colors.labelsSecondary
                    }
                    Column {
                        id: issue
                        x: Look.issueTextX
                        width: parent.width - x - 20
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.issueGap

                        Text {
                            width: parent.width
                            text: detail.issueTitle
                            color: Tokens.colors.labelsPrimary
                            font.pixelSize: WindowMetrics.body
                            font.weight: Font.Bold
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: detail.issueText
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            lineHeightMode: Text.FixedHeight
                            lineHeight: Look.issueLine
                        }
                    }
                }
            }

            // Deleting, while editing; Recover and Delete for an entry in Deleted.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                visible: detail.editing || detail.deleted

                PushButton {
                    visible: detail.deleted
                    text: "Recover"
                    onClicked: Keyring.recover(detail.entry.path)
                }
                PushButton {
                    style: PushButton.Destructive
                    text: detail.deleted ? "Delete" : "Delete Password"
                    onClicked: detail.host.deleteEntry()
                }
            }
            Text {
                width: parent.width
                visible: detail.deleted
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Tokens.colors.labelsSecondary
                font.pixelSize: WindowMetrics.caption
                text: detail.deleted ? "Deleted " + new Date(detail.entry.deleted).toLocaleDateString(Qt.locale(), "MMM d, yyyy")
                                       + ". It will be deleted for good after 30 days." : ""
            }
        }
    }

    readonly property bool reused: entry !== null && !wifi && entry.reused === true
    readonly property bool weak: entry !== null && !wifi && entry.weak === true
    readonly property bool issue: reused || weak
    readonly property string issueTitle: reused ? "Reused Password" : weak ? "Weak Password" : "No Issues Found"
    readonly property string issueText: reused
        ? "You use this password on " + entry.reuseCount + " websites. Using the same password on more than one website puts all of them at risk if one is compromised. Edit it, and change it on the website."
        : weak
        ? "This password is easy to guess: it is short, or made of words, runs or repeats that an attacker tries first. Edit it, and change it on the website, with a strong password."
        : "This password doesn’t appear to contain words or patterns that may be obvious to an attacker, and you aren’t reusing it for passwords saved across multiple services in Passwords."
}

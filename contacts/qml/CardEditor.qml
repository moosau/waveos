pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSContacts

// A card being made or changed, as Contacts' edit mode: the photo (a click chooses a
// picture, cut square), the name and company, then each kind of field with its label to
// choose and a red minus to take it away, and "add phone", "add email" and the like under
// them; the birthday, the groups and the notes. Done (in the toolbar) keeps it; Escape
// leaves it as it was.
Rectangle {
    id: editor

    required property var host
    required property PimContacts people

    readonly property var draft: host.draft
    readonly property var phoneLabels: ["mobile", "home", "work", "main", "home fax", "work fax", "pager", "other"]
    readonly property var emailLabels: ["home", "work", "other"]
    readonly property var urlLabels: ["homepage", "home", "work", "other"]
    readonly property var addressLabels: ["home", "work", "other"]

    // The lists being edited, put back into the draft as they change.
    property var phones: []
    property var emails: []
    property var urls: []
    property var addresses: []
    property string photo: ""
    property var birthday: undefined
    property var groups: []

    onDraftChanged: {
        if (!draft)
            return;
        phones = draft.phones.slice();
        emails = draft.emails.slice();
        urls = draft.urls.slice();
        addresses = draft.addresses.map(a => Object.assign({}, a));
        photo = draft.photo || "";
        birthday = draft.birthday;
        groups = draft.groups.slice();
    }
    // Goes up with each change, for what shows the draft (its initials) to read it again.
    property int edits: 0
    function store(name, value) {
        if (draft) {
            draft[name] = value;
            edits++;
        }
    }

    radius: Look.cardRadius
    color: Tokens.dark ? "#2c2c2e" : "#f2f2f7"

    component Field: TextField {
        property string key
        width: parent ? parent.width : 200
        text: editor.draft ? (editor.draft[key] || "") : ""
        onTextEdited: editor.store(key, text)
    }
    component Heading: Text {
        color: Tokens.colors.labelsSecondary
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }
    component AddButton: Text {
        signal pressed()
        color: Tokens.colors.accent
        font.pixelSize: 13
        MouseArea {
            anchors.fill: parent
            onClicked: parent.pressed()
        }
    }
    component Minus: Rectangle {
        signal pressed()
        width: 16
        height: 16
        radius: 8
        color: "#ff3b30"
        Rectangle {
            anchors.centerIn: parent
            width: 8
            height: 2
            radius: 1
            color: "white"
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: parent.pressed()
        }
    }
    // A labelled list (phones, e-mail addresses, web pages).
    component LabelledList: Column {
        id: labelled
        property string name
        property var labels: []
        property string add
        spacing: 6
        width: parent ? parent.width : 0
        Repeater {
            model: editor[labelled.name]
            Row {
                id: entry
                required property var modelData
                required property int index
                spacing: 8
                Minus {
                    anchors.verticalCenter: parent.verticalCenter
                    onPressed: {
                        const list = editor[labelled.name].slice();
                        list.splice(entry.index, 1);
                        editor[labelled.name] = list;
                        editor.store(labelled.name, list);
                    }
                }
                ChoiceButton {
                    controlSize: Design.Small
                    width: 100
                    readonly property var choices: labelled.labels.indexOf(entry.modelData.label) >= 0 ? labelled.labels
                                                   : labelled.labels.concat([entry.modelData.label])
                    model: choices
                    currentIndex: Math.max(0, choices.indexOf(entry.modelData.label))
                    onActivated: index => {
                        const list = editor[labelled.name].slice();
                        list[entry.index] = { label: choices[index], value: list[entry.index].value };
                        editor[labelled.name] = list;
                        editor.store(labelled.name, list);
                    }
                }
                TextField {
                    width: labelled.width - 140
                    text: entry.modelData.value
                    placeholderText: labelled.add.replace("add ", "")
                    onTextEdited: {
                        const list = editor[labelled.name];
                        list[entry.index] = { label: list[entry.index].label, value: text };
                        editor.store(labelled.name, list);
                    }
                }
            }
        }
        AddButton {
            text: labelled.add
            onPressed: {
                const list = editor[labelled.name].slice();
                const used = list.map(e => e.label);
                list.push({ label: labelled.labels.find(l => used.indexOf(l) < 0) || labelled.labels[0], value: "" });
                editor[labelled.name] = list;
                editor.store(labelled.name, list);
            }
        }
    }

    Flickable {
        anchors.fill: parent
        clip: true
        contentHeight: body.height + 30
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            x: 24
            width: parent.width - 48
            topPadding: 20
            spacing: 14

            // The photo, and the name beside it.
            Row {
                spacing: 18
                Item {
                    width: 96
                    height: 96
                    Avatar {
                        anchors.fill: parent
                        photo: editor.photo
                        initials: editor.edits >= 0 ? editor.host.initials(editor.draft) : ""
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 46
                        height: 20
                        radius: 10
                        color: Qt.rgba(0, 0, 0, 0.45)
                        Text {
                            anchors.centerIn: parent
                            text: "edit"
                            color: "white"
                            font.pixelSize: 11
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: photoMenu.popup()
                    }
                    Menu {
                        id: photoMenu
                        popupType: T.Popup.Window
                        MenuItem { text: "Choose Photo…"; onTriggered: photoDialog.open() }
                        MenuItem {
                            text: "Remove Photo"
                            enabled: editor.photo !== ""
                            onTriggered: {
                                editor.photo = "";
                                editor.store("photo", "");
                            }
                        }
                    }
                }
                Column {
                    width: body.width - 114
                    spacing: 6
                    Field { key: "first"; placeholderText: "First" }
                    Field { key: "last"; placeholderText: "Last" }
                    Field { key: "company"; placeholderText: "Company" }
                    Field { key: "jobTitle"; placeholderText: "Job Title" }
                    CheckBox {
                        text: "Company"
                        controlSize: Design.Small
                        checked: editor.draft ? editor.draft.isCompany : false
                        onToggled: editor.store("isCompany", checked)
                    }
                }
            }

            Heading { text: "Phone" }
            LabelledList { name: "phones"; labels: editor.phoneLabels; add: "add phone" }
            Heading { text: "Email" }
            LabelledList { name: "emails"; labels: editor.emailLabels; add: "add email" }
            Heading { text: "URL" }
            LabelledList { name: "urls"; labels: editor.urlLabels; add: "add URL" }

            Heading { text: "Address" }
            Column {
                width: parent.width
                spacing: 10
                Repeater {
                    model: editor.addresses
                    Row {
                        id: place
                        required property var modelData
                        required property int index
                        spacing: 8
                        Minus {
                            y: 6
                            onPressed: {
                                const list = editor.addresses.slice();
                                list.splice(place.index, 1);
                                editor.addresses = list;
                                editor.store("addresses", list);
                            }
                        }
                        ChoiceButton {
                            controlSize: Design.Small
                            width: 100
                            model: editor.addressLabels
                            currentIndex: Math.max(0, editor.addressLabels.indexOf(place.modelData.label))
                            onActivated: index => {
                                editor.addresses[place.index].label = editor.addressLabels[index];
                                editor.store("addresses", editor.addresses);
                            }
                        }
                        Column {
                            width: body.width - 140
                            spacing: 4
                            Repeater {
                                model: [["street", "Street"], ["city", "City"], ["region", "State"], ["code", "Postcode"], ["country", "Country"]]
                                TextField {
                                    required property var modelData
                                    width: parent.width
                                    text: place.modelData[modelData[0]] || ""
                                    placeholderText: modelData[1]
                                    onTextEdited: {
                                        editor.addresses[place.index][modelData[0]] = text;
                                        editor.store("addresses", editor.addresses);
                                    }
                                }
                            }
                        }
                    }
                }
                AddButton {
                    text: "add address"
                    onPressed: {
                        const list = editor.addresses.slice();
                        list.push({ label: list.length === 0 ? "home" : "work", street: "", city: "", region: "", code: "", country: "" });
                        editor.addresses = list;
                        editor.store("addresses", list);
                    }
                }
            }

            Heading { text: "Birthday" }
            Row {
                spacing: 8
                Minus {
                    visible: editor.birthday !== undefined && editor.birthday !== null
                    anchors.verticalCenter: parent.verticalCenter
                    onPressed: {
                        editor.birthday = undefined;
                        editor.store("birthday", undefined);
                    }
                }
                DateField {
                    visible: editor.birthday !== undefined && editor.birthday !== null
                    width: 140
                    value: editor.birthday || new Date()
                    onEdited: value => {
                        editor.birthday = value;
                        editor.store("birthday", value);
                    }
                }
                AddButton {
                    visible: editor.birthday === undefined || editor.birthday === null
                    text: "add birthday"
                    onPressed: {
                        const d = new Date(2000, 0, 1);
                        editor.birthday = d;
                        editor.store("birthday", d);
                    }
                }
            }

            Heading { text: "Groups" }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: editor.draft ? editor.host.groupsOf(editor.draft.source).concat(editor.groups.filter(g => editor.host.groupsOf(editor.draft.source).indexOf(g) < 0)) : []
                    CheckBox {
                        required property string modelData
                        controlSize: Design.Small
                        text: modelData
                        checked: editor.groups.indexOf(modelData) >= 0
                        onToggled: {
                            editor.groups = checked ? editor.groups.concat([modelData]) : editor.groups.filter(g => g !== modelData);
                            editor.store("groups", editor.groups);
                        }
                    }
                }
                TextField {
                    width: 140
                    controlSize: Design.Small
                    placeholderText: "New Group"
                    Keys.onReturnPressed: {
                        const name = text.trim();
                        if (name !== "" && editor.groups.indexOf(name) < 0) {
                            editor.groups = editor.groups.concat([name]);
                            editor.store("groups", editor.groups);
                        }
                        text = "";
                    }
                }
            }

            Heading { text: "Notes" }
            Rectangle {
                width: parent.width
                height: Math.max(70, notes.contentHeight + 16)
                radius: 8
                color: Tokens.colors.windowBackground
                border.width: 1
                border.color: Look.hairline()
                TextEdit {
                    id: notes
                    x: 8
                    y: 8
                    width: parent.width - 16
                    wrapMode: TextEdit.Wrap
                    text: editor.draft ? editor.draft.notes : ""
                    color: Tokens.colors.labelsPrimary
                    selectionColor: Tokens.colors.accent
                    font.pixelSize: 13
                    onTextChanged: if (activeFocus) editor.store("notes", text)
                }
            }

            Row {
                spacing: 8
                PushButton {
                    text: "Cancel"
                    onClicked: editor.host.finishEditing(false)
                }
                PushButton {
                    text: "Done"
                    style: PushButton.Preferred
                    onClicked: editor.host.finishEditing(true)
                }
            }
        }
    }

    FileDialog {
        id: photoDialog
        title: "Choose a Photo"
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.bmp *.gif)"]
        onAccepted: {
            const data = editor.people.photoFrom(selectedFile.toString());
            if (data !== "") {
                editor.photo = data;
                editor.store("photo", data);
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSContacts

// A card: a panel of the photo's colour (grey without
// one), the photo large in a circle and the name under it in white, then the card's
// fields in one group: the telephone numbers and e-mail addresses, the addresses, the web
// pages and birthday, the groups it is in, and the notes.
Rectangle {
    id: card

    required property var host
    property var contact: null

    readonly property color tint: {
        if (!contact || !contact.photo)
            return Look.plainCard;
        const c = card.host.cardColor(contact.photo);
        return c !== "" ? (Tokens.dark ? Qt.darker(c, 1.6) : c) : Look.plainCard;
    }

    radius: Look.cardRadius
    color: tint

    function address(a) {
        return [a.street, [a.city, a.region, a.code].filter(s => s).join(" "), a.country].filter(s => s).join("\n");
    }
    readonly property var reach: contact ? contact.phones.map(p => ({ label: p.label, value: p.value, link: "tel:" + p.value.replace(/\s/g, "") }))
                                                  .concat(contact.emails.map(e => ({ label: e.label, value: e.value, link: "mailto:" + e.value })))
                                         : []
    readonly property var places: contact ? contact.addresses.map(a => ({ label: a.label, value: address(a) })) : []
    readonly property var more: {
        if (!contact)
            return [];
        const list = contact.urls.map(u => ({ label: u.label, value: u.value, link: u.value.indexOf("://") > 0 ? u.value : "https://" + u.value }));
        if (contact.birthday)
            list.push({ label: "birthday", value: contact.birthday.toLocaleDateString(Qt.locale(), Locale.LongFormat).replace(/^[^,]*, /, "") });
        if (contact.nickname)
            list.push({ label: "nickname", value: contact.nickname });
        if (contact.groups.length > 0)
            list.push({ label: "groups", value: contact.groups.join(", ") });
        return list;
    }

    Flickable {
        anchors.fill: parent
        clip: true
        contentHeight: body.height + 30
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            width: parent.width
            topPadding: Look.avatarTop
            spacing: Look.groupGap

            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(Look.bigAvatar, card.height * 0.3)
                height: width
                photo: card.contact ? card.contact.photo : ""
                initials: card.host.initials(card.contact)
            }
            Item {
                width: 1
                height: Look.nameGap
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 40, Look.groupWidth + 60)
                spacing: 2
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: card.contact ? (card.contact.name || "No Name") : ""
                    Accessible.role: Accessible.StaticText
                    Accessible.name: text
                    color: "white"
                    font.family: Tokens.displayFamily
                    font.pixelSize: Look.nameSize
                    font.weight: Font.Bold
                }
                Text {
                    visible: text !== ""
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: card.contact && !card.contact.isCompany ? [card.contact.jobTitle, card.contact.company].filter(s => s).join(" — ") : ""
                    color: Qt.rgba(1, 1, 1, 0.82)
                    font.pixelSize: 15
                }
            }
            Item {
                width: 1
                height: 7
            }
            FieldGroup {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(Look.groupWidth, parent.width - 40)
                fields: card.contact ? card.reach.concat(card.places, card.more, [{ label: "Notes", value: card.contact.notes }]) : []
            }
        }
    }
}

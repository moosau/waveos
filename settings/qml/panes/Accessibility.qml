import QtQuick
import WaveOS.Design
import WaveOSSettings

// Accessibility, as WaveOS lays it out: what the pane is for in a box at the top, then a
// list of its pages in WaveOS's sections (Vision, Hearing, Motor), each row with its icon
// tile, in WaveOS's colour for it, and a chevron; pressed, that page shows its switches,
// and Back comes here again. Only the pages whose settings WaveOS applies are listed, in
// WaveOS's order. Settings WaveOS does not have (Hover Text, Read & Speak, Captions, Voice
// Control, Switch Control, Speech, ...) are left out, and with them the General section.
Pane {
    id: pane
    title: "Accessibility"

    Group {
        PaneHeader {
            title: "Accessibility"
            description: "Personalise this computer in ways that work best for you with accessibility features for vision, hearing and movement."
            iconSource: "qrc:/symbols/accessibility.svg"
        }
    }

    // A row of the list: the page's name in the list, the pane it opens (by its title in
    // the window's list of panes) when that is not the same, its icon and its tile's colour.
    component Page: Setting {
        required property string name
        property string page: name
        required property string icon
        property string colour: "graysBlack"
        title: name
        iconSource: Look.icon(icon)
        iconColorName: colour
        opens: true
        onActivated: pane.openPane(page)
    }

    Group {
        title: "Vision"

        Page { name: "Screen Reader"; icon: "text-speak-symbolic" }
        Page { name: "Zoom"; icon: "qrc:/symbols/magnifier.svg" }
        Page { name: "Display"; icon: "monitor-symbolic"; colour: "accentsBlue" }
        Page { name: "Motion"; icon: "speedometer-symbolic"; colour: "accentsGreen" }
    }

    Group {
        title: "Hearing"

        Page { name: "Audio"; icon: "qrc:/symbols/volume-high.svg"; colour: "accentsPink" }
    }

    Group {
        title: "Motor"

        Page { name: "Keyboard"; page: "Accessibility Keyboard"; icon: "qrc:/symbols/keyboard.svg" }
        Page { name: "Pointer Control"; icon: "qrc:/symbols/mouse.svg"; colour: "graysGray" }
    }
}

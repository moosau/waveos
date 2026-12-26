import QtQuick
import WaveOS.Design
import WaveOSSettings

// General, as WaveOS lays it out: the pane's large icon, name and what it is for in a box
// at the top, then a list of the pages it holds, in boxes, each row with its icon tile and
// a chevron; pressed, that page shows, and Back comes here again. Pages WaveOS does not
// have are left out; the rest keeps the order and boxes.
// Default Apps is Desktop & Dock's, as WaveOS has the default browser there.
Pane {
    id: pane
    title: "General"
    hero: true

    Group {
        PaneHero {
            title: "General"
            description: "Manage your overall setup and preferences, such as software updates, storage, language and login items."
            iconSource: "qrc:/symbols/pane-general.svg"
            iconColorName: "graysGray"
        }
    }

    component Page: Setting {
        required property string page
        required property string icon
        property string colour: "graysGray"
        title: page
        iconSource: Look.icon(icon)
        iconColorName: colour
        opens: true
        onActivated: pane.openPane(page)
    }

    Group {
        Page { page: "About"; icon: "qrc:/symbols/pane-about.svg" }
        Page { page: "Software Update"; icon: "qrc:/symbols/pane-general.svg" }
        Page { page: "Storage"; icon: "qrc:/symbols/pane-storage.svg" }
    }

    Group {
        Page { page: "Date & Time"; icon: "qrc:/symbols/clock.svg"; colour: "accentsBlue" }
        Page { page: "Language & Region"; icon: "qrc:/symbols/pane-network.svg"; colour: "accentsBlue" }
        Page { page: "Login Items & Extensions"; icon: "qrc:/symbols/pane-login-items.svg" }
        Page { page: "Sharing"; icon: "qrc:/symbols/share.svg" }
        Page { page: "Startup Disk"; icon: "qrc:/symbols/pane-storage.svg" }
    }

    Group {
        Page { page: "Transfer or Reset"; icon: "qrc:/symbols/restart.svg" }
    }
}

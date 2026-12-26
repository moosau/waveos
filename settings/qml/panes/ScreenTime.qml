import QtQuick
import WaveOS.Design
import WaveOSSettings

// Screen Time, as WaveOS has it: what it is
// for in a box at the top, then Limit Usage's App & Website Activity, which shows how long
// the screen was on and what for. It is the shell's record of the screen's use.
// Limits, downtime, communication and content restrictions, which are for a child's
// account and need a way to hold apps back, have nothing behind them here and are left out.
Pane {
    id: pane
    title: "Screen Time"

    Group {
        PaneHeader {
            title: "Screen Time"
            description: "See how long you use the computer each day and which apps you spend it in."
            iconSource: "qrc:/symbols/pane-screentime.svg"
            iconColorName: "accentsIndigo"
        }
    }

    Group {
        title: "Limit Usage"
        Setting {
            title: "App & Website Activity"
            iconSource: "qrc:/symbols/pane-activity.svg"
            iconColorName: "accentsBlue"
            opens: true
            height: Look.rowHeightScreenTime
            onActivated: pane.openPane("App & Website Activity")
        }
    }

    Footer {
        help: "The computer notes, minute by minute, how long its screen is on and which app is in front, and keeps it for a month. It stays on this computer."
    }
}

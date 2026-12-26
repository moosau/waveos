import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// "About <App>" for an app that has no About box of its own (the menu under the app's
// name always has the entry, as on WaveOS): a small alert with the app's icon, its name in
// bold and its version, from its launcher entry and its package (FrontWindow.about).
Alert {
    id: dialog

    // What it tells of: {name, icon, comment, version}; empty, and it is away.
    property var app: ({})
    readonly property string name: dialog.app.name ?? ""

    function tell(about) {
        dialog.app = about;
    }
    function done() {
        dialog.app = {};
    }

    shown: name.length > 0
    shade: false
    title: "About " + name

    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    onRaised: {
        requestActivate();
        okButton.forceActiveFocus();
    }

    // The app's own icon, where the design's alert has its icon.
    Item {
        x: D.Tokens.alertLooks.iconPadding[3]
        width: D.Tokens.alertLooks.iconSize
        height: D.Tokens.alertLooks.iconSize
        AppIcon {
            anchors.fill: parent
            name: dialog.app.icon ?? ""
        }
    }

    Alert.Words {
        Alert.Heading {
            text: dialog.name
        }
        Alert.Message {
            text: (dialog.app.version ?? "").length > 0 ? "Version " + dialog.app.version : (dialog.app.comment ?? "")
        }
        Alert.Message {
            visible: (dialog.app.version ?? "").length > 0 && (dialog.app.comment ?? "").length > 0
            text: dialog.app.comment ?? ""
            color: D.Tokens.colors.labelsSecondary
        }
    }

    Alert.Buttons {
        id: buttonRow

        Alert.Button {
            id: okButton
            width: buttonRow.each
            primary: true
            text: "OK"
            onClicked: dialog.done()
            Keys.onReturnPressed: dialog.done()
            Keys.onEnterPressed: dialog.done()
            Keys.onEscapePressed: dialog.done()
        }
    }
}

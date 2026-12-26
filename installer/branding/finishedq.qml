import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick

// The end: it is installed, and the computer can be restarted into it.
Step {
    picture: "logo.png"
    title: Branding.string(Branding.ProductName) + " Is Installed"
    subtitle: "Restart the computer to start using it. Take the installation disc out when it has shut down."

    // Asked for by the installer when the page comes up and goes.
    function onActivate() {
    }
    function onLeave() {
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 12

        Capsule {
            text: "Keep Trying " + Branding.string(Branding.ProductName)
            onPressed: ViewManager.quit()
        }
        Capsule {
            primary: true
            text: "Restart Now"
            onPressed: config.doRestart(true)
        }
    }
}

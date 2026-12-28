import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import QtQuick.Window

// The bar along the bottom of the installer: the way back at the left, a dot for each
// step in the middle, and the way on at the right, as WaveOS's Setup has them. The buttons
// say and do what the installer tells them through ViewManager.
Item {
    id: bar

    height: Look.barHeight

    // The bar is the last strip of the screen.
    Backdrop {
        anchors.fill: parent
        offset: Screen.height - bar.height
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: Look.barPadding
            verticalCenter: parent.verticalCenter
        }
        spacing: 12

        Capsule {
            visible: ViewManager.quitVisible
            text: ViewManager.quitLabel
            active: ViewManager.quitEnabled
            onPressed: ViewManager.quit()
        }
        Capsule {
            visible: ViewManager.backAndNextVisible
            text: ViewManager.backLabel
            active: ViewManager.backEnabled
            onPressed: ViewManager.back()
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 9

        Repeater {
            model: ViewManager

            Rectangle {
                required property int index
                width: Look.dotSize
                height: Look.dotSize
                radius: Look.dotSize / 2
                color: index === ViewManager.currentStepIndex ? Look.accent : Look.dot
            }
        }
    }

    Capsule {
        visible: ViewManager.backAndNextVisible
        anchors {
            right: parent.right
            rightMargin: Look.barPadding
            verticalCenter: parent.verticalCenter
        }
        primary: true
        text: ViewManager.nextLabel
        active: ViewManager.nextEnabled
        onPressed: ViewManager.next()
    }
}

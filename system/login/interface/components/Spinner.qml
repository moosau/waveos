import QtQuick

Item {
    id: spinnerContainer
    // Alone, the spinner stands exactly where the password field was.
    width: Config.spinnerDisplayText ? (spinner.width + Config.spinnerSpacing + spinnerText.width) * Config.generalScale : spinner.width
    height: Config.spinnerDisplayText ? childrenRect.height * Config.generalScale : spinner.height

    Behavior on opacity {
        enabled: Config.enableAnimations
        NumberAnimation {
            duration: 150
        }
    }
    Behavior on visible {
        enabled: Config.enableAnimations && Config.spinnerDisplayText
        ParallelAnimation {
            running: spinnerContainer.visible && Config.spinnerDisplayText
            NumberAnimation {
                target: spinnerText
                property: "anchors.topMargin"
                from: -spinner.height
                to: Config.spinnerSpacing
                duration: 300
                easing.type: Easing.OutQuart
            }
            NumberAnimation {
                target: spinnerEffect
                property: "opacity"
                from: 0.0
                to: 1.0
                duration: 200
            }
        }
    }

    // Eight spokes, the brightest going round them one spoke at a time, each fading behind it.
    Item {
        id: spinner
        width: Config.spinnerIconSize * Config.generalScale
        height: width
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
        }
    }
    Item {
        id: spinnerEffect
        anchors.fill: spinner
        opacity: Config.spinnerDisplayText ? 0.0 : 1.0

        readonly property int spokes: 8
        // The spoke that is brightest now.
        property int lit: 0

        Repeater {
            model: spinnerEffect.spokes

            Item {
                id: spoke
                required property int index
                // How many steps ago this spoke was the brightest.
                readonly property int age: (spinnerEffect.lit - index + spinnerEffect.spokes) % spinnerEffect.spokes
                anchors.fill: parent
                rotation: index * 360 / spinnerEffect.spokes

                Rectangle {
                    width: Math.max(1, spinner.width * 0.125)
                    height: spinner.height * 0.28
                    radius: width / 2
                    x: (parent.width - width) / 2
                    antialiasing: true
                    color: Config.spinnerColor
                    opacity: 1 - 0.75 * spoke.age / (spinnerEffect.spokes - 1)
                }
            }
        }

        NumberAnimation on lit {
            running: spinnerContainer.visible && Config.enableAnimations
            from: 0
            to: spinnerEffect.spokes
            duration: Config.spinnerTurn
            loops: Animation.Infinite
        }
    }

    Text {
        id: spinnerText
        visible: Config.spinnerDisplayText
        text: Config.spinnerText
        color: Config.spinnerColor
        font.pixelSize: Config.spinnerFontSize * Config.generalScale
        font.weight: Config.spinnerFontWeight
        font.family: Config.spinnerFontFamily
        anchors {
            top: spinner.bottom
            topMargin: Config.spinnerSpacing
            horizontalCenter: parent.horizontalCenter
        }

        onVisibleChanged: {
            if (visible && Config.enableAnimations && Config.spinnerDisplayText) {
                spinnerTextInterval.running = true;
            } else {
                spinnerTextAnimation.running = false;
                spinnerTextInterval.running = false;
            }
        }

        SequentialAnimation on scale {
            id: spinnerTextAnimation
            running: false
            loops: Animation.Infinite
            NumberAnimation {
                from: 1.0
                to: 1.05
                duration: 900
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                from: 1.05
                to: 1.0
                duration: 900
                easing.type: Easing.InOutQuad
            }
        }
    }

    Timer {
        id: spinnerTextInterval
        interval: 3500
        repeat: false
        running: false
        onTriggered: {
            spinnerTextAnimation.running = true;
        }
    }

    Component.onDestruction: {
        if (spinnerTextInterval) {
            spinnerTextInterval.running = false;
            spinnerTextInterval.stop();
        }
        if (spinnerTextAnimation) {
            spinnerTextAnimation.running = false;
            spinnerTextAnimation.stop();
        }
    }
}

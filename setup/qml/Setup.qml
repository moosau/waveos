import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import WaveOS.Design
import WaveOSSetup

// Setup: what an account sees the first time it logs in: "hello" written out over the
// whole screen; then, in one panel in the
// middle, accessibility, Wi-Fi, the time zone, the choice between the light look and the
// dark one, where things are, and then the desktop. It covers the whole screen, the
// wallpaper blurred behind it. Everything in it is drawn by the design system
// (WaveOS.Design): the panel is its Sheet, the buttons its push buttons, the looks' names
// its radio buttons, the tips its settings form; Look.qml keeps only where they go.
Window {
    id: window

    // The step showing (0 is the greeting, the rest the panel's), and how many there are.
    property int step: Math.max(0, Math.min(firstStep, steps - 1))
    readonly property int steps: pages.children.length + 1
    readonly property bool onFirst: step === 0
    readonly property bool onLast: step === steps - 1
    // The panel's steps, by where they are.
    readonly property int accessibilityStep: 1
    readonly property int wifiStep: 2

    // Where things are, for the step that says so: [{icon, tint, name, about}], the tint
    // a colour of the design system's palette by name.
    readonly property var tips: [
        { icon: "search-symbolic", tint: "graysGray", name: "Search", about: "Press Meta and Space, or the grid in the Dock, to find and open any app." },
        { icon: "view-app-grid-symbolic", tint: "accentsBlue", name: "The Dock", about: "Your apps along the bottom of the screen. It moves aside for a window that needs the room." },
        { icon: "settings-configure-symbolic", tint: "graysGray", name: "Settings", about: "Appearance, wallpaper, sound and the rest, from the menu at the top left." },
        { icon: "system-lock-screen-symbolic", tint: "accentsGreen", name: "Lock Screen", about: "Your wallpaper is there too. A video wallpaper plays while the screen is locked." },
    ]

    visible: true
    color: "black"
    title: "Setup"

    // Over everything, menu bar and dock included, and the only thing keys go to.
    LayerShell.Window.scope: "waveos-setup"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    // The design system follows the look and accent as they are chosen here, at once,
    // rather than when the desktop has taken them up.
    Binding {
        target: Tokens
        property: "dark"
        value: appearance.dark
    }
    Binding {
        target: Tokens
        property: "chosenAccent"
        value: appearance.accent
    }

    function goOn() {
        if (onLast) {
            setup.finish();
        } else {
            step += 1;
        }
    }

    // The wallpaper, out of focus.
    Image {
        id: wallpaper
        anchors.fill: parent
        source: "file://" + wallpapers.picture(wallpapers.current, appearance.dark)
        sourceSize: Qt.size(width / 2, height / 2)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: Look.backdropBlur
        blurMax: 64
        autoPaddingEnabled: false
    }

    // The greeting, over the whole screen until it is gone on from; Return goes on too.
    Hello {
        anchors.fill: parent
        running: window.onFirst
        opacity: window.onFirst ? 1 : 0
        visible: opacity > 0
        focus: window.onFirst
        onStarted: window.goOn()
        Keys.onReturnPressed: window.goOn()
        Keys.onEnterPressed: window.goOn()

        Behavior on opacity {
            NumberAnimation { duration: Look.helloFade; easing.type: Easing.InOutQuad }
        }
    }

    // The panel: the design system's sheet, which dims the wallpaper behind it. It is
    // there from the greeting on, for as long as Setup is, and Escape does not close it.
    Sheet {
        id: panel
        visible: !window.onFirst
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Look.helloFade; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: Look.helloFade; easing.type: Easing.OutCubic }
        }
        width: Look.panelWidth
        height: Look.panelHeight
        padding: 0
        closePolicy: T.Popup.NoAutoClose

        Item {
            anchors.fill: parent
            focus: true

            Keys.onReturnPressed: window.goOn()
            Keys.onEnterPressed: window.goOn()

            // The steps, side by side; the one showing is slid into the panel.
            Item {
                id: stage
                anchors {
                    fill: parent
                    margins: Look.panelPadding
                    bottomMargin: Look.buttonBottom + onward.height + Look.buttonClearance
                }
                clip: true

                Row {
                    id: pages
                    x: -Math.max(0, window.step - 1) * stage.width
                    height: parent.height

                    Behavior on x {
                        NumberAnimation {
                            duration: Look.stepSlide
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Look.stepCurve
                        }
                    }

                    AccessibilityStep {
                        width: stage.width
                        height: stage.height
                    }

                    WiFiStep {
                        width: stage.width
                        height: stage.height
                        shown: window.step === window.wifiStep
                    }

                    TimeZoneStep {
                        width: stage.width
                        height: stage.height
                    }

                    Step {
                        width: stage.width
                        height: stage.height
                        icon: "preferences-desktop-theme-global-symbolic"
                        title: "Choose Your Look"
                        subtitle: "Light, dark, or Auto: light during the day and dark at night. For every window, the menu bar and the Dock, and the wallpaper follows. You can change it at any time in Settings."

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Look.lookCardSpacing

                            LookCard {
                                name: "Light"
                                darkLook: false
                                chosen: !appearance.automatic && !appearance.dark
                                onPicked: appearance.dark = false
                            }
                            LookCard {
                                name: "Dark"
                                darkLook: true
                                chosen: !appearance.automatic && appearance.dark
                                onPicked: appearance.dark = true
                            }
                            LookCard {
                                name: "Auto"
                                darkLook: false
                                automatic: true
                                chosen: appearance.automatic
                                onPicked: appearance.automatic = true
                            }
                        }
                    }

                    Step {
                        width: stage.width
                        height: stage.height
                        title: "Find Your Way Around"
                        subtitle: "A few things worth knowing before you start."

                        // A settings form of one section: a row for each, its tile, name and
                        // a line about it.
                        FormSection {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(parent.width, Look.tipsWidth)

                            Repeater {
                                model: window.tips

                                FormRow {
                                    required property var modelData
                                    title: modelData.name
                                    subtitle: modelData.about
                                    iconSource: "image://icon/" + modelData.icon
                                    iconColorName: modelData.tint
                                    iconSize: AccessoryIcon.Large
                                }
                            }
                        }
                    }

                    Step {
                        width: stage.width
                        height: stage.height
                        icon: "emblem-ok-symbolic"
                        titleOnly: true
                        title: "You're All Set"
                        subtitle: "WaveOS is ready. Everything you chose here can be changed later in Settings."
                    }
                }
            }

            // The way back, at the upper left, in the accent colour.
            // Neither button takes the keyboard's focus: Return always goes on.
            PushButton {
                visible: window.step > window.accessibilityStep
                x: Look.backLeft
                y: Look.backY - height / 2
                style: PushButton.Borderless
                controlSize: Design.Large
                text: "Back"
                focusPolicy: Qt.NoFocus
                // Setup is all that is on the screen, and the window keys go to.
                windowActive: true
                onClicked: window.step -= 1
            }
            // The way on, at the lower right: the default button, the one Return presses.
            PushButton {
                id: onward
                anchors {
                    right: parent.right
                    rightMargin: Look.buttonRight
                    bottom: parent.bottom
                    bottomMargin: Look.buttonBottom
                }
                width: Math.max(Look.continueMinWidth, implicitWidth)
                style: PushButton.Neutral
                controlSize: Design.XL
                // Accessibility is passed over with Not Now until a feature has been turned
                // on there.
                text: window.onLast ? "Start Using WaveOS"
                    : window.step === window.accessibilityStep && access.revision === 0 ? "Not Now" : "Continue"
                focusPolicy: Qt.NoFocus
                windowActive: true
                onClicked: window.goOn()
            }
        }
    }
}

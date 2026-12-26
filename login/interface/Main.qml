import "."
import QtQuick
import SddmComponents
import QtQuick.Effects
import "components"

Item {
    id: root
    // "lockState" lists the accounts under the clock; "loginState" is one account's picture
    // and password field. The clock is common to both and never leaves.
    state: "lockState"

    // TODO: Add own translations: https://github.com/sddm/sddm/wiki/Localization
    property var textConstants: TranslationManager
    property bool capsLockOn: false
    // With one account there is nothing to choose: no list, and its password is asked for
    // from the start.
    readonly property bool singleAccount: userModel.count === 1

    // While an account is picked, the wallpaper is that account's own. The greeter knows
    // where those are and offers them as `wallpapers`; a stock SDDM greeter does not.
    property bool useUserWallpapers: config.boolValue("use-user-wallpapers")
    readonly property string userWallpaper: state === "loginState" && useUserWallpapers && typeof wallpapers !== "undefined" ? wallpapers.forUser(loginScreen.userName) : ""
    // That account's wallpaper is a video: it plays, in a loop, over its first frame.
    readonly property string userVideo: state === "loginState" && useUserWallpapers && typeof wallpapers !== "undefined" ? wallpapers.videoForUser(loginScreen.userName) : ""
    readonly property string wallpaperPath: userWallpaper || (state === "lockState" ? Config.lockScreenBackground : Config.loginScreenBackground)

    // Whether the wallpaper is bright in a part of the screen, given as shares of its
    // width and height. Only a greeter that offers `wallpapers` can tell.
    function brightBehind(left, top, right, bottom) {
        return typeof wallpapers !== "undefined" && wallpaperPath.startsWith("/") && wallpapers.brightIn(wallpaperPath, left, top, right, bottom);
    }
    // Where the status signs are, in the top right corner, and where the clock and date are.
    Binding {
        target: Config
        property: "statusOnBright"
        value: root.brightBehind(0.82, 0, 1, 0.06)
    }
    Binding {
        target: Config
        property: "clockOnBright"
        value: root.brightBehind(0.3, 0.07, 0.7, 0.27)
    }

    // Whether the wallpaper is blurred or its colours changed (theme.conf): not by default.
    readonly property bool wallpaperTreated: backgroundEffect.blurMax > 0 || backgroundEffect.brightness !== 0 || backgroundEffect.saturation !== 0
    // The wallpaper as drawn, for anything that frosts it. A video's still and not the video:
    // blurred they are alike, and blurring anew for every frame of it, for each pane of glass,
    // was more than the computer had time for between two frames, and the video stuck.
    readonly property Item backdrop: wallpaperTreated ? backgroundEffect : backgroundContainer
    // How far above the bottom edge the login area ends: the bottom of the password field.
    readonly property real accountAreaMargin: Config.loginAreaMargin * Config.generalScale
    // The list ends higher, so that its last picture is exactly where the login area's
    // picture is: picking the last account moves nothing but the name.
    readonly property real accountListMargin: accountAreaMargin + loginScreen.belowAvatar - Config.userListRowPadding * Config.generalScale

    // Drawn by the processor alone, with no shaders: nothing can be blurred or cut to a
    // shape, and whatever would be glass says so by being plain.
    readonly property bool plainDrawing: GraphicsInfo.api === GraphicsInfo.Software

    // The password was right. Everything fades from the wallpaper, which is left for the
    // desktop to arrive over.
    property bool leaving: false
    Connections {
        target: sddm
        function onLoginSucceeded() {
            root.leaving = true;
            stillHere.restart();
        }
        function onLoginFailed() {
            root.leaving = false;
        }
    }
    // A session that never starts must not leave an empty screen behind.
    Timer {
        id: stillHere
        interval: 8000
        onTriggered: {
            root.leaving = false;
            loginScreen.promptShown = true;
            loginScreen.safeStateChange("normal");
        }
    }

    Component.onCompleted: {
        if (keyboard)
            capsLockOn = keyboard.capsLock;
        // With no accounts to list there is nothing to pick: ask for a name straight away.
        if (!loginScreen.foundUsers) {
            state = "loginState";
            loginScreen.promptShown = true;
        } else if (singleAccount) {
            loginScreen.selectUser(0);
            state = "loginState";
            loginScreen.avatarLanded = true;
            loginScreen.promptShown = true;
            focusRetryTimer.start();
        }
    }
    onCapsLockOnChanged: {
        loginScreen.updateCapsLock();
    }

    states: [
        State {
            name: "lockState"
            PropertyChanges {
                target: backgroundEffect
                blurMax: Config.lockScreenBlur
                brightness: Config.lockScreenBrightness
                saturation: Config.lockScreenSaturation
            }
        },
        State {
            name: "loginState"
            PropertyChanges {
                target: backgroundEffect
                blurMax: Config.loginScreenBlur
                brightness: Config.loginScreenBrightness
                saturation: Config.loginScreenSaturation
            }
        }
    ]
    transitions: Transition {
        enabled: Config.enableAnimations
        PropertyAnimation {
            duration: Config.motionMorph
            properties: "blurMax,brightness,saturation"
        }
    }

    Item {
        id: mainFrame
        property variant geometry: screenModel.geometry(screenModel.primary)
        x: geometry.x
        y: geometry.y
        width: geometry.width
        height: geometry.height

        // The wallpaper and, over it, the account's video, whose first frame it is.
        Item {
            id: scene
            anchors.fill: parent

            Wallpaper {
                id: backgroundContainer
                anchors.fill: parent
                path: root.wallpaperPath
                plain: root.state === "lockState" ? Config.lockScreenUseBackgroundColor : Config.loginScreenUseBackgroundColor
                plainColor: root.state === "lockState" ? Config.lockScreenBackgroundColor : Config.loginScreenBackgroundColor
            }
            Film {
                anchors.fill: parent
                path: root.userVideo
                onStruggled: {
                    if (typeof wallpapers.videoStruggled === "function")
                        wallpapers.videoStruggled(loginScreen.userName);
                }
            }
        }

        // Blurs or tints the whole of it, where that is asked for; otherwise it is one more
        // drawing of the whole screen for nothing.
        MultiEffect {
            id: backgroundEffect
            source: visible ? scene : null
            anchors.fill: parent
            visible: root.wallpaperTreated
            blurEnabled: blurMax > 0
            blur: blurMax > 0 ? 1.0 : 0.0
            autoPaddingEnabled: false
        }

        Item {
            id: screenContainer
            anchors.fill: parent
            opacity: root.leaving ? 0 : 1

            Behavior on opacity {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionLeave
                    easing.type: Easing.OutCubic
                }
            }

            StatusArea {
                id: statusArea
                z: 3
                // The layout and power buttons stand at its two ends as part of the same
                // line; the ones after it need their room kept, whether or not they show.
                readonly property real buttonInset: (Config.menuAreaButtonsSize - Config.powerIconSize) / 2 * Config.generalScale
                layoutChosenBeside: Config.layoutDisplay && (Config.layoutPosition === "status-before" || Config.layoutPosition === "status-after")
                anchors {
                    top: parent.top
                    right: parent.right
                    topMargin: Config.statusAreaMarginTop * Config.generalScale
                    rightMargin: Config.statusAreaMarginRight * Config.generalScale + (loginScreen.menuAfterWidth > 0 ? loginScreen.menuAfterWidth - buttonInset : 0)
                }
            }

            LockScreen {
                id: lockScreen
                z: root.state === "lockState" ? 2 : 1
                anchors.fill: parent
                enabled: root.state === "lockState"
                listingUsers: root.state === "lockState"
                listMargin: root.accountListMargin
                onLoginRequested: userIndex => {
                    if (!openLogin.running && !closeLogin.running) {
                        loginScreen.selectUser(userIndex);
                        openLogin.start();
                    }
                }
            }

            // One account's picture, carried between its row in the list and the login area,
            // so the two read as a single surface rearranging and not two screens swapping.
            Avatar {
                id: travellingAvatar
                z: 3
                visible: false
                source: loginScreen.userIcon
                username: loginScreen.userName
                active: true

                property rect destination

                function place(area) {
                    x = area.x;
                    y = area.y;
                    width = area.width;
                    height = area.height;
                }
                function listSlot() {
                    const slot = lockScreen.users.avatarRect(loginScreen.userIndex);
                    return lockScreen.users.mapToItem(screenContainer, slot);
                }
                function loginSlot() {
                    return loginScreen.avatar.mapToItem(screenContainer, Qt.rect(0, 0, loginScreen.avatar.width, loginScreen.avatar.height));
                }
            }

            ParallelAnimation {
                id: travel
                NumberAnimation {
                    target: travellingAvatar
                    property: "x"
                    to: travellingAvatar.destination.x
                    duration: Config.enableAnimations ? Config.motionMorph : 0
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: travellingAvatar
                    property: "y"
                    to: travellingAvatar.destination.y
                    duration: Config.enableAnimations ? Config.motionMorph : 0
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: travellingAvatar
                    properties: "width,height"
                    to: travellingAvatar.destination.width
                    duration: Config.enableAnimations ? Config.motionMorph : 0
                    easing.type: Easing.OutCubic
                }
            }

            // The list leaves while the picture travels; the password field arrives after.
            SequentialAnimation {
                id: openLogin
                ScriptAction {
                    script: {
                        travellingAvatar.place(travellingAvatar.listSlot());
                        travellingAvatar.destination = travellingAvatar.loginSlot();
                        travellingAvatar.visible = true;
                        lockScreen.users.absentAvatar = loginScreen.userIndex;
                        root.state = "loginState";
                    }
                }
                ScriptAction {
                    script: travel.start()
                }
                PauseAnimation {
                    duration: Config.enableAnimations ? Config.motionMorph : 0
                }
                ScriptAction {
                    script: {
                        loginScreen.avatarLanded = true;
                        travellingAvatar.visible = false;
                        loginScreen.promptShown = true;
                        loginScreen.safeStateChange("normal");
                        focusRetryTimer.retryCount = 0;
                        focusRetryTimer.start();
                    }
                }
            }

            // The password field leaves first; then the picture travels back as the list returns.
            SequentialAnimation {
                id: closeLogin
                ScriptAction {
                    script: loginScreen.promptShown = false
                }
                PauseAnimation {
                    duration: Config.enableAnimations ? Config.motionExit : 0
                }
                ScriptAction {
                    script: {
                        travellingAvatar.place(travellingAvatar.loginSlot());
                        travellingAvatar.destination = travellingAvatar.listSlot();
                        travellingAvatar.visible = true;
                        loginScreen.avatarLanded = false;
                        root.state = "lockState";
                        travel.start();
                    }
                }
                PauseAnimation {
                    duration: Config.enableAnimations ? Config.motionMorph : 0
                }
                ScriptAction {
                    script: {
                        lockScreen.users.absentAvatar = -1;
                        travellingAvatar.visible = false;
                    }
                }
            }

            Timer {
                id: focusRetryTimer
                interval: 50
                repeat: true
                property int retryCount: 0
                property int maxRetries: 20

                onTriggered: {
                    retryCount++;

                    loginScreen.resetFocus();

                    var focusReached = false;
                    if (loginScreen.userNeedsPassword) {
                        focusReached = loginScreen.password.input.activeFocus;
                    } else {
                        focusReached = loginScreen.loginButton.activeFocus;
                    }

                    if (focusReached || retryCount >= maxRetries) {
                        stop();
                    }
                }
            }

            LoginScreen {
                id: loginScreen
                z: root.state === "loginState" ? 2 : 1
                anchors.fill: parent
                enabled: root.state === "loginState"
                soleAccount: root.singleAccount
                statusItem: statusArea
                onClose: {
                    if (loginScreen.foundUsers && !root.singleAccount && !openLogin.running && !closeLogin.running)
                        closeLogin.start();
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import SddmComponents

// What is on screen once an account is picked: its picture, and the password field under it.
Item {
    id: loginScreen
    signal close
    signal toggleLayoutPopup

    state: "normal"
    property bool stateChanging: false
    function safeStateChange(newState) { // This is probably overkill, but whatever
        if (!stateChanging) {
            stateChanging = true;
            state = newState;
            stateChanging = false;
        }
    }
    onStateChanged: {
        if (state === "normal") {
            resetFocus();
        }
    }

    readonly property alias password: password
    readonly property alias loginButton: loginButton
    readonly property alias avatar: activeAvatar

    property bool showKeyboard: !Config.virtualKeyboardStartHidden

    property bool foundUsers: userModel.count > 0

    // The picture has arrived from the list and is drawn here, not still on its way.
    property bool avatarLanded: false
    // The password area is on screen.
    property bool promptShown: false
    // The only account on the machine: there is no list to go back to.
    property bool soleAccount: false

    // The corner readout, which the menu buttons stand beside.
    property Item statusItem: null
    // What those buttons need to the right of it.
    readonly property real menuAfterWidth: menuArea.statusAfterWidth
    // From the bottom of the picture to the bottom of the password field: the name and
    // the field, and the gaps above each.
    readonly property real belowAvatar: loginContainer.height - loginContainer.avatarSize

    // Login info
    property int sessionIndex: 0
    property int userIndex: 0
    property string userName: ""
    property string userRealName: ""
    property string userIcon: ""
    property bool userNeedsPassword: true

    // The columns of SDDM's user model.
    readonly property int nameRole: Qt.UserRole + 1
    readonly property int realNameRole: Qt.UserRole + 2
    readonly property int iconRole: Qt.UserRole + 4
    readonly property int needsPasswordRole: Qt.UserRole + 5

    function selectUser(index) {
        const read = role => userModel.data(userModel.index(index, 0), role);
        userIndex = index;
        userName = read(nameRole);
        userRealName = read(realNameRole);
        userIcon = read(iconRole);
        userNeedsPassword = read(needsPasswordRole);
        sddm.currentUser = userName;
        password.text = "";
        updateCapsLock();
    }

    // Return was pressed while a password was still being checked, or just after one
    // was refused: what has been typed since is sent as soon as it can be.
    property bool submitWaiting: false

    // The account a password is for. Never empty while there are accounts: what was
    // picked, or failing that the model's own answer, or the last account to sign in.
    function accountToSignIn() {
        if (!foundUsers)
            return userInput.text;
        return userName || userModel.data(userModel.index(userIndex, 0), nameRole) || userModel.lastUser || "";
    }

    function login() {
        // One password at a time: a second sent while the first is being checked is
        // dropped with no answer, which would leave this screen waiting for ever.
        if (state === "authenticating" || settling.running) {
            submitWaiting = true;
            return;
        }
        submitWaiting = false;
        const user = accountToSignIn();
        if (user && user !== "") {
            const typed = password.text;
            safeStateChange("authenticating");
            // The field is emptied here, once, as its password leaves; never later. It
            // goes on taking keys behind the spinner, so whatever is in it when the
            // answer comes was typed since and is kept.
            password.text = "";
            unanswered.restart();
            sddm.login(user, typed, sessionIndex);
        } else {
            loginMessage.warn(TranslationManager.promptUser || "Enter your user!", "error");
        }
    }
    Connections {
        function onLoginSucceeded() {
            unanswered.stop();
            loginScreen.submitWaiting = false;
            loginScreen.promptShown = false;
        }
        // A refused password is answered by the shake alone, with no words. A refusal
        // can be reported twice; the second finds nothing waiting and is ignored.
        function onLoginFailed() {
            if (loginScreen.state !== "authenticating")
                return;
            unanswered.stop();
            safeStateChange("normal");
            loginScreen.updateCapsLock();
            refusal.restart();
            settling.restart();
        }
        function onInformationMessage(message) {
            loginMessage.warn(message, "error");
        }
        target: sddm
    }

    // A refusal can be reported twice, and the second is not to be taken for the answer to the
    // next password: a Return just after one waits here. (The program that checked the refused
    // one may take longer to go, on a busy computer: ../../sddm/greeter.patch waits for that.)
    Timer {
        id: settling
        interval: 400
        onTriggered: {
            if (!loginScreen.submitWaiting)
                return;
            loginScreen.submitWaiting = false;
            if (password.text.length > 0)
                loginScreen.login();
        }
    }
    // No answer at all, right or wrong: the field comes back.
    Timer {
        id: unanswered
        interval: 30000
        onTriggered: {
            loginScreen.submitWaiting = false;
            if (loginScreen.state === "authenticating")
                loginScreen.safeStateChange("normal");
        }
    }

    function updateCapsLock() {
        if (root.capsLockOn && loginScreen.state !== "authenticating") {
            loginMessage.warn(TranslationManager.capslockWarning || "Caps Lock is on", "warning");
        } else {
            loginMessage.clear();
        }
    }

    function resetFocus() {
        if (!loginScreen.foundUsers) {
            userInput.input.forceActiveFocus();
        } else {
            if (loginScreen.userNeedsPassword) {
                password.input.forceActiveFocus();
            } else {
                loginButton.forceActiveFocus();
            }
        }
    }

    // Sized for the picture, the name and the field only, and hung a fixed way above the
    // bottom edge. A message under the field overflows instead of pushing them up.
    Item {
        id: loginContainer
        readonly property real avatarSize: loginScreen.foundUsers && Config.loginAreaShowNamePhoto ? Config.avatarActiveSize * Config.generalScale : 0
        readonly property real nameHeight: accountName.visible ? accountName.anchors.topMargin + accountName.implicitHeight : 0
        width: Math.max(avatarSize, loginLayout.width)
        height: avatarSize + nameHeight + Config.passwordInputMarginTop * Config.generalScale + loginLayout.height
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: root.accountAreaMargin
        }

        Avatar {
            id: activeAvatar
            width: loginContainer.avatarSize
            height: loginContainer.avatarSize
            anchors.horizontalCenter: parent.horizontalCenter
            source: loginScreen.userIcon
            username: loginScreen.userName
            active: true
            visible: loginScreen.foundUsers && Config.loginAreaShowNamePhoto
            opacity: loginScreen.avatarLanded ? 1 : 0
        }

        WallpaperText {
            id: accountName
            visible: loginScreen.foundUsers && Config.loginAreaShowNamePhoto
            // In the list the name was beside the picture; it arrives under it once the
            // picture has.
            opacity: loginScreen.avatarLanded ? 1 : 0

            Behavior on opacity {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionExit
                }
            }
            anchors {
                top: activeAvatar.bottom
                topMargin: Config.loginAreaNameMarginTop * Config.generalScale
                horizontalCenter: parent.horizontalCenter
            }
            text: loginScreen.userRealName || loginScreen.userName
            color: Config.userListColor
            font.family: Config.userListFontFamily
            font.pixelSize: Config.userListFontSize * Config.generalScale
            font.weight: Config.userListFontWeight
        }

        // The message an administrator set in Settings > Lock Screen, centred above the account,
        // as on the lock screen.
        WallpaperText {
            visible: Config.lockMessageDisplay && Config.lockMessageText.length > 0
            width: Math.min(implicitWidth, 600 * Config.generalScale)
            anchors {
                bottom: parent.top
                bottomMargin: Config.lockMessageMarginBottom * Config.generalScale
                horizontalCenter: parent.horizontalCenter
            }
            text: Config.lockMessageText
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Config.userListColor
            font.family: Config.userListFontFamily
            font.pixelSize: Config.lockMessageFontSize * Config.generalScale
            font.weight: 500
        }

        Reveal {
            id: loginLayout
            shown: loginScreen.promptShown
            z: 200
            width: fields.width
            height: fields.height
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }

            Column {
                id: fields
                spacing: Config.passwordInputMarginTop * Config.generalScale
                transform: Translate {
                    id: refusalOffset
                }

                Text {
                    width: loginArea.width
                    visible: !loginScreen.foundUsers
                    text: TranslationManager.noUsersFound
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Config.warningMessageErrorColor
                    font.pixelSize: Math.max(8, Config.passwordInputFontSize * Config.generalScale)
                    font.family: Config.passwordInputFontFamily
                }

                Input {
                    id: userInput
                    visible: !loginScreen.foundUsers
                    width: loginArea.width
                    icon: Config.getIcon("user-default")
                    placeholder: TranslationManager.username
                    enabled: loginScreen.state !== "authenticating"
                    onAccepted: {
                        loginScreen.login();
                    }
                }

                Item {
                    width: loginArea.width
                    height: loginArea.height

                    RowLayout {
                        id: loginArea
                        height: Config.passwordInputHeight * Config.generalScale
                        spacing: Config.loginButtonMarginLeft
                        // Kept in the layout while signing in, so nothing under it shifts.
                        opacity: loginScreen.state === "authenticating" ? 0 : 1

                        Input {
                            id: password
                            Layout.alignment: Qt.AlignHCenter
                            // Still taking keys while a password is checked, though the
                            // spinner stands in its place: nothing typed early is lost.
                            enabled: loginScreen.state === "normal" || loginScreen.state === "authenticating"
                            visible: loginScreen.userNeedsPassword || !loginScreen.foundUsers
                            icon: Config.getIcon(Config.passwordInputIcon)
                            placeholder: TranslationManager.password
                            isPassword: true
                            // As on WaveOS's lock screen: "Enter Password" under the name until
                            // the first key, the field forming round it then.
                            hintWhenEmpty: true
                            onAccepted: {
                                loginScreen.login();
                            }
                        }

                        IconButton {
                            id: loginButton
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: width // Fix button not resizing when label updates
                            height: password.height
                            visible: !Config.loginButtonHideIfNotNeeded || !loginScreen.userNeedsPassword
                            enabled: loginScreen.state !== "authenticating"
                            activeFocusOnTab: true
                            icon: Config.getIcon(Config.loginButtonIcon)
                            label: TranslationManager.login ? TranslationManager.login : "Login"
                            showLabel: Config.loginButtonShowTextIfNoPassword && !loginScreen.userNeedsPassword
                            tooltipText: !Config.tooltipsDisableLoginButton && (!Config.loginButtonShowTextIfNoPassword || loginScreen.userNeedsPassword) ? (TranslationManager.login || TranslationManager.login) : ""
                            iconSize: Config.loginButtonIconSize
                            fontFamily: Config.loginButtonFontFamily
                            fontSize: Config.loginButtonFontSize
                            fontWeight: Config.loginButtonFontWeight
                            contentColor: Config.loginButtonContentColor
                            activeContentColor: Config.loginButtonActiveContentColor
                            backgroundColor: Config.loginButtonBackgroundColor
                            backgroundOpacity: Config.loginButtonBackgroundOpacity
                            activeBackgroundColor: Config.loginButtonActiveBackgroundColor
                            activeBackgroundOpacity: Config.loginButtonActiveBackgroundOpacity
                            borderSize: Config.loginButtonBorderSize
                            borderColor: Config.loginButtonBorderColor
                            borderRadiusLeft: password.visible ? Config.loginButtonBorderRadiusLeft : Config.loginButtonBorderRadiusRight
                            borderRadiusRight: Config.loginButtonBorderRadiusRight
                            onClicked: {
                                loginScreen.login();
                            }
                        }
                    }

                    Spinner {
                        id: spinner
                        anchors.centerIn: parent
                        visible: loginScreen.state === "authenticating"
                    }
                }
            }

            // A refused password: the field shakes its head. Out to the left, then side
            // to side at one even speed, and back to the middle from the right.
            SequentialAnimation {
                id: refusal
                property real reach: Config.motionShake * Config.generalScale
                NumberAnimation {
                    target: refusalOffset
                    property: "x"
                    to: -refusal.reach
                    duration: Config.motionShakeStep
                }
                SequentialAnimation {
                    loops: Math.max(2, Config.motionShakeCount) - 1
                    NumberAnimation {
                        target: refusalOffset
                        property: "x"
                        to: refusal.reach
                        duration: Config.motionShakeStep * 2
                    }
                    NumberAnimation {
                        target: refusalOffset
                        property: "x"
                        to: -refusal.reach
                        duration: Config.motionShakeStep * 2
                    }
                }
                NumberAnimation {
                    target: refusalOffset
                    property: "x"
                    to: refusal.reach
                    duration: Config.motionShakeStep * 2
                }
                NumberAnimation {
                    target: refusalOffset
                    property: "x"
                    to: 0
                    duration: Config.motionShakeStep
                }
            }

            WallpaperText {
                id: loginMessage
                property bool capslockWarning: false
                font.pixelSize: Config.warningMessageFontSize * Config.generalScale
                font.family: Config.warningMessageFontFamily
                font.weight: Config.warningMessageFontWeight
                color: Config.warningMessageNormalColor
                visible: text !== "" && loginScreen.state !== "authenticating" && (capslockWarning ? loginScreen.userNeedsPassword : true)
                opacity: visible ? 1.0 : 0.0
                anchors {
                    top: fields.bottom
                    topMargin: Config.warningMessageMarginTop * Config.generalScale
                    horizontalCenter: fields.horizontalCenter
                }

                Component.onCompleted: {
                    if (root.capsLockOn)
                        loginMessage.warn(TranslationManager.capslockWarning || "Caps Lock is on", "warning");
                }

                Behavior on opacity {
                    enabled: Config.enableAnimations
                    NumberAnimation {
                        duration: Config.motionHover
                    }
                }

                function warn(message, type) {
                    clear();
                    text = message;
                    color = type === "error" ? Config.warningMessageErrorColor : (type === "warning" ? Config.warningMessageWarningColor : Config.warningMessageNormalColor);
                    if (message === (TranslationManager.capslockWarning || "Caps Lock is on"))
                        capslockWarning = true;
                }

                function clear() {
                    text = "";
                    capslockWarning = false;
                }
            }
        }
    }

    MenuArea {
        id: menuArea
        statusItem: loginScreen.statusItem
        opacity: loginScreen.promptShown ? 1 : 0

        Behavior on opacity {
            enabled: Config.enableAnimations
            NumberAnimation {
                duration: Config.motionExit
            }
        }
    }
    CVKeyboard {}

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_Escape) {
            if (loginScreen.state === "authenticating") {
                event.accepted = false;
                return;
            }
            loginScreen.close();
        } else if (event.key === Qt.Key_CapsLock) {
            root.capsLockOn = !root.capsLockOn;
        }
        event.accepted = true;
    }

    // Anywhere that is not the login area goes back to the account list.
    MouseArea {
        z: -1
        anchors.fill: parent
        onClicked: {
            if (loginScreen.state === "normal")
                loginScreen.close();
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Item {
    id: input

    signal accepted

    property string placeholder: ""
    property alias input: textField
    property bool isPassword: false
    property alias text: textField.text
    property string icon: ""
    property bool enabled: true
    // While nothing is typed, show only the placeholder, as a line of text on the wallpaper;
    // the field forms around the first character.
    property bool hintWhenEmpty: false
    // A round button at the end of the field sends what was typed, as Return does. It is
    // only there once something has been typed.
    property bool submittable: isPassword
    readonly property bool submitShown: submittable && !restingAsHint && (textField.text.length > 0 || textField.preeditText.length > 0)
    readonly property real submitSize: Config.passwordInputSubmitSize * Config.generalScale
    // From the button to the field's edge, the same all round it.
    readonly property real submitInset: (height - submitSize) / 2
    readonly property bool restingAsHint: hintWhenEmpty && textField.text.length === 0 && textField.preeditText.length === 0

    readonly property real edgePadding: Config.passwordInputPadding * Config.generalScale
    // Where typed text starts: after the icon, if there is one.
    readonly property real textStart: icon.visible ? icon.x + icon.width + edgePadding / 2 : edgePadding

    width: Config.passwordInputWidth * Config.generalScale
    height: Config.passwordInputHeight * Config.generalScale

    TextField {
        id: textField
        anchors.fill: parent
        color: Config.passwordInputContentColor
        enabled: input.enabled
        echoMode: input.isPassword ? TextInput.Password : TextInput.Normal
        passwordCharacter: Config.passwordInputMaskedCharacter
        activeFocusOnTab: true
        selectByMouse: true
        verticalAlignment: TextField.AlignVCenter
        // Password dots come from WaveOS Password Dots only (system/password-dots). A text
        // font here has ● stripped by fontconfig, so the field would show empty squares.
        font.family: input.isPassword ? "WaveOS Password Dots" : Config.passwordInputFontFamily
        // The dots have a size of their own: at the size of the words they are specks.
        font.pixelSize: Math.max(8, (input.isPassword ? Config.passwordInputDotSize : Config.passwordInputFontSize) * Config.generalScale)
        font.letterSpacing: input.isPassword ? Config.passwordInputDotSpacing * Config.generalScale : 0
        background: Glass {
            radius: Config.passwordInputBorderRadius * Config.generalScale
            tint: Config.passwordInputBackgroundColor
            tintOpacity: Config.passwordInputBackgroundOpacity
            borderSize: Config.passwordInputBorderSize * Config.generalScale
            borderColor: Config.passwordInputBorderColor
            sheen: Config.passwordInputSheen
            opacity: input.restingAsHint ? 0 : 1

            Behavior on opacity {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionHover
                }
            }
        }
        // A cursor at the start of a field that is not drawn yet would sit beside the hint.
        cursorDelegate: Rectangle {
            width: Math.max(1, Math.round(Config.generalScale))
            color: textField.color
            visible: textField.activeFocus && !input.restingAsHint

            SequentialAnimation on opacity {
                running: textField.activeFocus && !input.restingAsHint
                loops: Animation.Infinite
                PropertyAction {
                    value: 1
                }
                PauseAnimation {
                    duration: Application.styleHints.cursorFlashTime / 2
                }
                PropertyAction {
                    value: 0
                }
                PauseAnimation {
                    duration: Application.styleHints.cursorFlashTime / 2
                }
            }
        }
        leftPadding: input.textStart
        rightPadding: input.submitShown ? input.submitSize + 2 * input.submitInset : input.edgePadding
        onAccepted: input.accepted()

        Image {
            id: icon
            visible: Config.passwordInputDisplayIcon && !input.restingAsHint
            source: input.icon
            x: input.edgePadding
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, Config.passwordInputIconSize * Config.generalScale)
            height: width
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectFit
            opacity: input.enabled ? 1.0 : 0.3
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1
                colorizationColor: textField.color
            }

            Behavior on opacity {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionExit
                }
            }
        }

        Rectangle {
            id: submit
            visible: opacity > 0
            width: input.submitSize
            height: width
            radius: width / 2
            anchors {
                right: parent.right
                rightMargin: input.submitInset
                verticalCenter: parent.verticalCenter
            }
            color: textField.color
            opacity: !input.submitShown ? 0 : (!input.enabled ? 0.3 : (submitPointer.hovered ? Config.passwordInputSubmitActiveBackgroundOpacity : Config.passwordInputSubmitBackgroundOpacity))
            // It grows into place as it appears.
            scale: input.submitShown ? 1 : 0.6

            Behavior on opacity {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionHover
                }
            }
            Behavior on scale {
                enabled: Config.enableAnimations
                NumberAnimation {
                    duration: Config.motionExit
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
                }
            }
            HoverHandler {
                id: submitPointer
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                enabled: input.enabled && input.submitShown
                onTapped: input.accepted()
            }

            // The sign is dark on the light button, as if cut out of it.
            Image {
                id: submitSign
                anchors.centerIn: parent
                width: Math.max(1, Config.passwordInputSubmitIconSize * Config.generalScale)
                height: width
                sourceSize: Qt.size(width, height)
                source: Config.getIcon(Config.passwordInputSubmitIcon)
                visible: false
            }
            MultiEffect {
                anchors.fill: submitSign
                source: submitSign
                colorization: 1
                colorizationColor: Config.passwordInputSubmitIconColor
                opacity: Config.passwordInputSubmitIconColor.a
            }
        }

        Text {
            id: placeholderLabel
            x: input.restingAsHint ? (parent.width - width) / 2 : input.textStart
            anchors.verticalCenter: parent.verticalCenter
            visible: textField.text.length === 0 && textField.preeditText.length === 0
            text: input.placeholder
            color: textField.color
            // Resting as a hint it is smaller and brighter, as "Enter Password" under the
            // name; in the field, the field's placeholder.
            opacity: input.restingAsHint ? Config.passwordInputHintOpacity : Config.passwordInputPlaceholderOpacity
            // Not the field's own font: for a password that one has dots and nothing else.
            font.family: Config.passwordInputPlaceholderFontFamily
            font.pixelSize: Math.max(8, (input.restingAsHint ? Config.passwordInputHintFontSize : Config.passwordInputFontSize) * Config.generalScale)
            font.weight: input.restingAsHint ? Config.passwordInputHintFontWeight : Font.Normal
        }
    }
}

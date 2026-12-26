import QtQuick
import QtQuick.Effects

Rectangle {
    id: avatar
    property string shape: Config.avatarShape
    property string source: ""
    property string username: ""
    property bool active: false
    property int squareRadius: (shape == "circle") ? this.width : (Config.avatarBorderRadius === 0 ? 1 : Config.avatarBorderRadius * Config.generalScale)
    property color strokeColor: active ? Config.avatarActiveBorderColor : Config.avatarInactiveBorderColor
    property int strokeSize: active ? (Config.avatarActiveBorderSize * Config.generalScale) : (Config.avatarInactiveBorderSize * Config.generalScale)

    // How many pictures in a row failed to load: the account's own, then the stand-in face.
    property int failedLoads: 0
    readonly property url placeholderIcon: Config.getIcon("user-default")
    // The account's own picture, then a face picked for the name, then an icon. The
    // picture chosen in Settings reaches this screen as faces/<name>.face.icon, made by
    // waveos-set-face; a home directory cannot be read from here.
    readonly property url shownSource: {
        if (failedLoads === 0 && !isDefaultSDDMAvatar(source))
            return source;
        if (failedLoads <= 1 && username.length > 0)
            return standInFace(username);
        return placeholderIcon;
    }

    function skipFailedPicture() {
        if (faceImage.status === Image.Error)
            // With only SDDM's stand-in, the first picture tried was already the face.
            failedLoads = isDefaultSDDMAvatar(source) && failedLoads === 0 ? 2 : failedLoads + 1;
    }

    onSourceChanged: failedLoads = 0
    onUsernameChanged: failedLoads = 0

    radius: squareRadius
    color: "transparent"
    antialiasing: true

    // SDDM's own stand-in, the grey silhouette it gives an account with no picture:
    // faces/.face.icon, with no account name before it. An account's picture is a
    // different file (faces/<name>.face.icon, or the one in its home), and is kept.
    function isDefaultSDDMAvatar(sourcePath) {
        if (!sourcePath || sourcePath.length === 0)
            return true;
        return /\/faces\/\.face\.icon$/.test(sourcePath.toString());
    }

    // The same face for the same name every time.
    function standInFace(name) {
        const faceCount = 15;
        var hash = 0;
        for (var i = 0; i < name.length; i++)
            hash = ((hash << 5) - hash + name.charCodeAt(i)) | 0;
        return Qt.resolvedUrl("../faces/face-" + (Math.abs(hash) % faceCount + 1) + ".png");
    }

    Image {
        id: faceImage
        source: avatar.shownSource
        anchors.fill: parent
        // Read at the size it is shown, in the screen's own pixels: scaled once, well,
        // as the file is opened. Left to the graphics card, a large photograph shown this
        // small came out soft.
        sourceSize: Qt.size(Math.ceil(avatar.width * Screen.devicePixelRatio), Math.ceil(avatar.height * Screen.devicePixelRatio))
        antialiasing: true
        visible: false
        smooth: true

        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter

        onStatusChanged: {
            // Moving on to the next picture from inside the load that failed would
            // re-enter the binding that chose it; it is done once that has unwound.
            if (status === Image.Error && avatar.shownSource !== avatar.placeholderIcon)
                Qt.callLater(avatar.skipFailedPicture);
        }
    }

    MultiEffect {
        anchors.fill: faceImage
        source: faceImage
        antialiasing: true
        maskEnabled: true
        maskSource: faceImageMask
        maskSpreadAtMin: 1.0
        maskThresholdMax: 1.0
        maskThresholdMin: 0.5
        // The icon is a single-colour drawing and takes the text colour; photos are left alone.
        colorization: avatar.shownSource === avatar.placeholderIcon ? 1 : 0
        colorizationColor: Config.passwordInputContentColor
    }

    Item {
        id: faceImageMask

        height: this.width
        layer.enabled: true
        layer.smooth: true
        visible: false
        width: faceImage.width

        Rectangle {
            height: this.width
            radius: avatar.squareRadius
            width: faceImage.width
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: avatar.squareRadius
        color: "transparent"
        border.width: avatar.strokeSize
        border.color: avatar.strokeColor
        antialiasing: true
    }
}

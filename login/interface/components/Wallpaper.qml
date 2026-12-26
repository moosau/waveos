import QtQuick

// The picture behind everything. Changing `path` fades the new picture in over the old
// one, once it has loaded, so there is never a blank frame between the two.
Item {
    id: wallpaper

    // An absolute path, a file: URL, or the name of a file in backgrounds/.
    property string path: ""
    // Shown instead of any picture when `plain` is set, and behind a picture that fails.
    property color plainColor: "black"
    property bool plain: false

    readonly property url source: {
        if (path.length === 0)
            return "";
        if (path.startsWith("/"))
            return encodeURI("file://" + path);
        if (path.startsWith("file://"))
            return path;
        return Qt.resolvedUrl("../backgrounds/" + path);
    }

    // The two layers take turns: one shows while the other loads the next picture.
    property bool firstShowing: true
    readonly property Image showing: firstShowing ? first : second
    readonly property Image waiting: firstShowing ? second : first

    onSourceChanged: {
        if (source.toString() === showing.source.toString()) {
            // Changed back before the other picture arrived: forget that one.
            waiting.source = "";
        } else {
            waiting.source = source;
        }
    }
    Component.onCompleted: first.source = source

    function bringInIfLoaded(layer) {
        if (layer === waiting && layer.status === Image.Ready)
            firstShowing = !firstShowing;
    }

    Rectangle {
        anchors.fill: parent
        color: wallpaper.plainColor
    }

    component Layer: Image {
        anchors.fill: parent
        visible: !wallpaper.plain
        // The picture at a path can be replaced while this screen is up.
        cache: false
        asynchronous: true
        // Decoded at the size it is shown; wallpapers are often several times the screen.
        sourceSize: Qt.size(wallpaper.width, wallpaper.height)
        mipmap: true
        opacity: wallpaper.showing === this ? 1 : 0
        fillMode: {
            if (Config.backgroundFillMode === "stretch")
                return Image.Stretch;
            if (Config.backgroundFillMode === "fit")
                return Image.PreserveAspectFit;
            return Image.PreserveAspectCrop;
        }
        onStatusChanged: wallpaper.bringInIfLoaded(this)

        Behavior on opacity {
            enabled: Config.enableAnimations
            NumberAnimation {
                duration: Config.motionWallpaper
                easing.type: Easing.InOutQuad
            }
        }
    }

    Layer {
        id: first
    }
    Layer {
        id: second
    }
}

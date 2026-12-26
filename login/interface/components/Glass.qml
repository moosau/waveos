import QtQuick
import QtQuick.Effects

// A pane of glass over the wallpaper: what is behind it, blurred and made richer, under a
// tint, with light caught along its edge. Its outline is a rounded rectangle, or, given a
// `shape`, whatever that item draws: the clock's numerals are glass cut to their own text.
Item {
    id: glass

    property Item backdrop: root.backdrop
    property real radius: height / 2
    property color tint: "#FFFFFF"
    property real tintOpacity: 0
    property color borderColor: "transparent"
    property real borderSize: 0
    // Light falling on the pane from above: brightest along the top, gone by the middle,
    // with a faint return along the bottom. 0 is none, 1 is full.
    property real sheen: 0
    // The outline, when it is not a rounded rectangle: an item the size of this pane, drawn
    // in white, hidden, and with a layer (`visible: false; layer.enabled: true`).
    property Item shape: null
    // Brightness of the lit edge of a `shape`: a line of light along its lower right edge
    // and a fainter one along its upper left. 0 is none.
    property real rim: 0
    // How far the two copies of a shape are moved apart to leave those lines.
    property real rimWidth: 1

    // Without shaders nothing here can be blurred or cut to a shape; a rounded pane is then
    // a plain tint, and whoever passed a `shape` draws it some other way.
    readonly property bool plain: root.plainDrawing === true
    readonly property bool frosted: !plain && Config.glassBlur > 0 && backdrop !== null
    // A tint has less to stand on when the wallpaper under it is sharp.
    readonly property real shownTintOpacity: frosted ? tintOpacity : Math.min(1, tintOpacity * 1.5)

    // Re-reads where this pane sits over the wallpaper. Deferred, because the position is
    // only final once the layout around it has settled.
    function track() {
        Qt.callLater(glass.readPosition);
    }
    function readPosition() {
        if (!glass.backdrop)
            return;
        const origin = glass.mapToItem(glass.backdrop, 0, 0);
        slice.sourceRect = Qt.rect(origin.x, origin.y, glass.width, glass.height);
    }

    Component.onCompleted: track()
    onXChanged: track()
    onYChanged: track()
    onWidthChanged: track()
    onHeightChanged: track()

    Connections {
        target: glass.backdrop
        function onWidthChanged() {
            glass.track();
        }
        function onHeightChanged() {
            glass.track();
        }
    }

    ShaderEffectSource {
        id: slice
        sourceItem: glass.frosted ? glass.backdrop : null
        visible: false
    }

    Rectangle {
        id: roundedShape
        anchors.fill: parent
        radius: glass.radius
        antialiasing: true
        visible: false
        layer.enabled: !glass.plain && glass.shape === null
    }

    // All that is seen in the pane, before it is cut to its outline.
    Item {
        id: body
        anchors.fill: parent
        visible: false
        layer.enabled: !glass.plain

        MultiEffect {
            anchors.fill: parent
            visible: glass.frosted
            source: slice
            blurEnabled: true
            blur: 1
            blurMax: Config.glassBlur
            saturation: Config.glassSaturation
            brightness: Config.glassBrightness
            autoPaddingEnabled: false
        }

        Rectangle {
            anchors.fill: parent
            color: glass.tint
            opacity: glass.shownTintOpacity
        }

        Rectangle {
            anchors.fill: parent
            visible: glass.sheen > 0
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.rgba(1, 1, 1, 0.2 * glass.sheen)
                }
                GradientStop {
                    position: 0.5
                    color: Qt.rgba(1, 1, 1, 0)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(1, 1, 1, 0.07 * glass.sheen)
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        visible: !glass.plain
        source: body
        maskEnabled: true
        maskSource: glass.shape !== null ? glass.shape : roundedShape
        // The outline's own soft edge is kept, so the pane's edge is as smooth as it.
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    // The same pane with nothing to cut it: a rounded tint.
    Rectangle {
        anchors.fill: parent
        visible: glass.plain && glass.shape === null
        radius: glass.radius
        color: glass.tint
        opacity: glass.shownTintOpacity
    }

    // The lit edges of a shape. Each is the shape with a copy of itself, moved a little,
    // cut out of it: what is left is a line along the side the copy moved away from.
    Item {
        id: movedDownRight
        anchors.fill: parent
        visible: false
        layer.enabled: upperEdge.visible

        ShaderEffectSource {
            x: glass.rimWidth * 0.75
            y: glass.rimWidth
            width: parent.width
            height: parent.height
            sourceItem: upperEdge.visible ? glass.shape : null
        }
    }
    MultiEffect {
        id: upperEdge
        anchors.fill: parent
        visible: !glass.plain && glass.shape !== null && glass.rim > 0
        source: glass.shape
        opacity: glass.rim * 0.6
        maskEnabled: true
        maskInverted: true
        maskSource: movedDownRight
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Item {
        id: movedUpLeft
        anchors.fill: parent
        visible: false
        layer.enabled: upperEdge.visible

        ShaderEffectSource {
            x: -glass.rimWidth * 0.75
            y: -glass.rimWidth
            width: parent.width
            height: parent.height
            sourceItem: upperEdge.visible ? glass.shape : null
        }
    }
    MultiEffect {
        anchors.fill: parent
        visible: upperEdge.visible
        source: glass.shape
        opacity: glass.rim
        maskEnabled: true
        maskInverted: true
        maskSource: movedUpLeft
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Rectangle {
        anchors.fill: parent
        visible: glass.shape === null && glass.borderSize > 0
        radius: glass.radius
        color: "transparent"
        border.width: glass.borderSize
        border.color: glass.borderColor
    }
}

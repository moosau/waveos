import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The crosshair of the area screenshot (Meta+Shift+4), over every screen, and its window mode.
//
// The pointer is a crosshair with the place under it in figures beside it (across, then
// down, in points from the screen's top left). Dragging draws out the part to take, shaded
// light grey inside a thin edge as WaveOS shades it (the rest of the screen as it is; only the
// toolbar's part dims round it), with its width and height in figures instead; letting go
// takes it. While dragging, Shift holds one side where it is (the one the pointer next moves
// along), Option grows the part from its middle, and Space held moves the whole part.
// Escape gives up. Space before dragging is window mode: the pointer is a camera, the
// window under it tinted light blue, and a click takes that window with its shadow, on a
// see-through picture (Option-click without the shadow); Space again goes back.
//
// The bar's Capture Selected Window comes here in window mode too. The taking itself is
// screenshot.takeArea() and takeWindow() (Screenshot.cpp), which put this away first.
Instantiator {
    id: overlay

    model: Qt.application.screens

    delegate: Window {
        id: window

        required property var modelData

        // Where this screen is on the desktop.
        readonly property real screenX: modelData.virtualX
        readonly property real screenY: modelData.virtualY

        // The part being dragged out: WaveOS's light translucent grey, and its thin edge.
        readonly property color shade: Qt.rgba(0.62, 0.62, 0.62, 0.35)
        readonly property color edge: Qt.rgba(0.85, 0.85, 0.85, 0.75)
        // WaveOS's tint over the window the camera is on: a light blue.
        readonly property color tint: Qt.rgba(0.43, 0.66, 1.0, 0.38)
        // Its corners, rounded as the windows' are (shared/window/look.h).
        readonly property int windowRadius: 16
        // The figures beside the pointer: from its middle to their top left.
        readonly property int figuresX: 12
        readonly property int figuresY: 4

        // Where the pointer is, in this window.
        property real px: -100
        property real py: -100
        property bool inside: false
        // Dragging: where it began and the corner being pulled.
        property bool dragging: false
        property real ax: 0
        property real ay: 0
        property real ex: 0
        property real ey: 0
        // Shift: "" not held, "pending" held but not yet said which side, "x" or "y" the
        // coordinate of the pulled corner that stays put.
        property string lock: ""
        property real lockFromX: 0
        property real lockFromY: 0
        property bool fromMiddle: false
        property bool moving: false

        // The part chosen, in this window.
        readonly property rect part: {
            let x1 = ax, y1 = ay;
            const x2 = ex, y2 = ey;
            if (fromMiddle) {
                x1 = ax - (x2 - ax);
                y1 = ay - (y2 - ay);
            }
            const left = Math.max(0, Math.min(x1, x2));
            const top = Math.max(0, Math.min(y1, y2));
            const right = Math.min(width, Math.max(x1, x2));
            const bottom = Math.min(height, Math.max(y1, y2));
            return Qt.rect(Math.round(left), Math.round(top), Math.max(0, Math.round(right - left)), Math.max(0, Math.round(bottom - top)));
        }

        // The window under the pointer, in window mode: the frontmost that holds it.
        readonly property var hovered: {
            if (!screenshot.windowMode || !inside) {
                return null;
            }
            const gx = screenX + px, gy = screenY + py;
            for (const w of screenshot.windows) {
                if (gx >= w.x && gx < w.x + w.width && gy >= w.y && gy < w.y + w.height) {
                    return w;
                }
            }
            return null;
        }

        screen: modelData
        visible: screenshot.selecting
        color: "transparent"
        title: "Screenshot Selection"

        LayerShell.Window.scope: "screenshot"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

        onVisibleChanged: {
            dragging = false;
            lock = "";
            fromMiddle = false;
            moving = false;
            if (visible) {
                requestActivate();
                keys.forceActiveFocus();
            } else {
                inside = false;
            }
        }

        function begin(x, y) {
            ax = x;
            ay = y;
            ex = x;
            ey = y;
            dragging = true;
        }
        function pull(x, y, modifiers) {
            const dx = x - px, dy = y - py;
            px = x;
            py = y;
            if (!dragging) {
                return;
            }
            fromMiddle = (modifiers & Qt.AltModifier) !== 0;
            if (moving) {
                // Space: the whole part goes with the pointer.
                ax += dx;
                ay += dy;
                ex += dx;
                ey += dy;
                lockFromX += dx;
                lockFromY += dy;
                return;
            }
            if (lock === "pending") {
                // The side that stays is the one across the way the pointer goes next.
                const mx = Math.abs(x - lockFromX), my = Math.abs(y - lockFromY);
                if (mx >= 2 || my >= 2) {
                    lock = mx > my ? "y" : "x";
                }
            }
            if (lock !== "x") {
                ex = x;
            }
            if (lock !== "y") {
                ey = y;
            }
        }
        function shift(down) {
            if (down && dragging) {
                lock = "pending";
                lockFromX = px;
                lockFromY = py;
            } else if (!down) {
                lock = "";
            }
        }
        function finish() {
            dragging = false;
            const p = part;
            if (p.width < 2 && p.height < 2) {
                // A click without a drag takes nothing; the crosshair stays.
                return;
            }
            screenshot.takeArea(Qt.rect(screenX + p.x, screenY + p.y, p.width, p.height));
        }

        Item {
            id: keys
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    screenshot.cancelSelecting();
                } else if (event.key === Qt.Key_Space) {
                    if (!event.isAutoRepeat) {
                        if (window.dragging) {
                            window.moving = true;
                        } else {
                            screenshot.windowMode = !screenshot.windowMode;
                        }
                    }
                } else if (event.key === Qt.Key_Shift) {
                    if (!event.isAutoRepeat) {
                        window.shift(true);
                    }
                } else if (event.key === Qt.Key_Alt) {
                    window.fromMiddle = window.dragging;
                }
                event.accepted = true;
            }
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Space && !event.isAutoRepeat) {
                    window.moving = false;
                } else if (event.key === Qt.Key_Shift && !event.isAutoRepeat) {
                    window.shift(false);
                } else if (event.key === Qt.Key_Alt) {
                    window.fromMiddle = false;
                }
                event.accepted = true;
            }

            // The part being dragged out, shaded inside its edge.
            Rectangle {
                visible: window.dragging && !screenshot.windowMode
                x: window.part.x
                y: window.part.y
                width: window.part.width
                height: window.part.height
                color: window.shade
                border.width: 1
                border.color: window.edge
            }

            // The window the camera is on.
            Rectangle {
                readonly property var w: window.hovered
                visible: w !== null
                x: w ? w.x - window.screenX : 0
                y: w ? w.y - window.screenY : 0
                width: w ? w.width : 0
                height: w ? w.height : 0
                radius: w && !w.desktop ? window.windowRadius : 0
                color: window.tint
                antialiasing: true
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                // The pointer is drawn here instead.
                cursorShape: Qt.BlankCursor
                acceptedButtons: Qt.LeftButton

                onEntered: {
                    window.px = area.mouseX;
                    window.py = area.mouseY;
                    window.inside = true;
                }
                onExited: window.inside = false
                onPositionChanged: mouse => {
                    window.inside = true;
                    window.pull(mouse.x, mouse.y, mouse.modifiers);
                }
                onPressed: mouse => {
                    window.px = mouse.x;
                    window.py = mouse.y;
                    if (!screenshot.windowMode) {
                        window.begin(mouse.x, mouse.y);
                    }
                }
                onReleased: mouse => {
                    if (screenshot.windowMode) {
                        if (window.hovered) {
                            screenshot.takeWindow(window.hovered.id, (mouse.modifiers & Qt.AltModifier) === 0);
                        }
                    } else if (window.dragging) {
                        window.finish();
                    }
                }
            }

            ScreenshotPointer {
                visible: window.inside
                x: window.px
                y: window.py
                camera: screenshot.windowMode
            }

            // The figures: where the pointer is, or how large the part is.
            Column {
                visible: window.inside && !screenshot.windowMode
                x: Math.round(window.px + window.figuresX)
                y: Math.round(window.py + window.figuresY)
                spacing: -2

                Repeater {
                    model: window.dragging ? [window.part.width, window.part.height] : [Math.round(window.px), Math.round(window.py)]

                    Text {
                        required property var modelData
                        text: modelData
                        color: "black"
                        style: Text.Outline
                        styleColor: Qt.rgba(1, 1, 1, 0.9)
                        font.family: D.Tokens.calloutRegular.family
                        font.pixelSize: D.WindowMetrics.caption
                        font.weight: Font.Medium
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }
}

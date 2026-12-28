import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The timer's countdown (Options > Timer, 5 or 10 seconds): the seconds left, large, on a
// square of glass in the middle of what is to be taken, as WaveOS counts down before its
// timed screenshots and recordings. Only the square takes clicks; the rest of the screen
// can be used meanwhile, to open the menu that is to be in the picture. It is gone a few
// frames before the picture is taken (Screenshot.cpp).
Window {
    id: window

    readonly property int side: 132
    readonly property int radius: 30
    // Where the square goes: the middle of the part to be taken, on this screen.
    readonly property rect area: screenshot.countdownArea

    visible: screenshot.countdown > 0
    color: "transparent"
    title: "Screenshot Countdown"

    LayerShell.Window.scope: "screenshot-countdown"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Glass {
        id: square
        width: window.side
        height: window.side
        radius: window.radius
        // Only the square takes clicks.
        maskInput: true
        x: {
            const middle = window.area.width > 0 ? window.area.x - Screen.virtualX + window.area.width / 2 : window.width / 2;
            return Math.round(Math.max(20, Math.min(window.width - width - 20, middle - width / 2)));
        }
        y: {
            const middle = window.area.height > 0 ? window.area.y - Screen.virtualY + window.area.height / 2 : window.height / 2;
            return Math.round(Math.max(40, Math.min(window.height - height - 20, middle - height / 2)));
        }

        Text {
            anchors.centerIn: parent
            text: screenshot.countdown
            color: D.Tokens.colors.labelsPrimary
            font.family: D.Tokens.bodyRegular.family
            font.pixelSize: 72
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
    }
}

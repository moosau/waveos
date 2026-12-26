import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

// A small sign in one colour: a symbolic icon of the system's icon set, or one of the few
// shapes the shell draws itself, so that they are the same on every icon set.
Item {
    id: sign

    // The icon's name in the icon set. Not used when `shape` is set.
    property string icon: ""
    // A shape drawn here in place of an icon: "tick" (an entry switched on), "chevron"
    // (an entry that opens a further menu), "search" (a magnifying glass), "toggles"
    // (two switches, for Control Center), "battery", "wifi" (a fan of three arcs over a
    // dot) or "wired" (a cable: three dots between two arrow heads).
    property string shape: ""
    property color ink: D.Tokens.colors.labelsVibrantPrimaryAlpha
    property int size: Look.statusIconSize
    // For the battery: how full it is, from 0 to 1.
    property real level: 1
    // For Wi-Fi: how many of its three arcs are lit (the rest are faint), and that it is
    // off, which strikes it through.
    property int bars: 3
    property bool off: false

    // The same colour, fainter: the battery's case round what is left in it.
    readonly property color faint: Qt.rgba(ink.r, ink.g, ink.b, ink.a * 0.45)
    // How thick the lines of a shape are.
    readonly property real line: 1.5

    implicitWidth: shape === "tick" ? 10 : shape === "chevron" ? 5 : shape === "search" ? 13
        : shape === "toggles" ? 14 : shape === "battery" ? 25 : shape === "wifi" ? 17
        : shape === "wired" ? 19 : size
    implicitHeight: shape === "tick" ? 9 : shape === "chevron" ? 9 : shape === "search" ? 13
        : shape === "toggles" ? 13 : shape === "battery" ? 12 : shape === "wifi" ? 13
        : shape === "wired" ? 9 : size
    width: implicitWidth
    height: implicitHeight

    Image {
        id: picture
        anchors.fill: parent
        sourceSize: Qt.size(width * 2, height * 2)
        source: sign.shape.length === 0 && sign.icon.length > 0 ? "image://icon/" + sign.icon : ""
        visible: false
    }
    // The icon set's signs follow the system's text colour; here they follow `ink`.
    MultiEffect {
        anchors.fill: picture
        visible: sign.shape.length === 0
        source: picture
        colorization: 1
        colorizationColor: sign.ink
        brightness: 1
    }

    // A tick: a short stroke down and a long one up.
    Item {
        anchors.fill: parent
        visible: sign.shape === "tick"

        Rectangle {
            x: 2.25 - width / 2
            y: 6.6 - height / 2
            width: 5.9
            height: sign.line
            radius: height / 2
            rotation: 47
            color: sign.ink
            antialiasing: true
        }
        Rectangle {
            x: 6.5 - width / 2
            y: 4.5 - height / 2
            width: 10.8
            height: sign.line
            radius: height / 2
            rotation: -53.7
            color: sign.ink
            antialiasing: true
        }
    }

    // An arrow head pointing right.
    Item {
        anchors.fill: parent
        visible: sign.shape === "chevron"

        Rectangle {
            x: 2.5 - width / 2
            y: 2.5 - height / 2
            width: 7
            height: sign.line
            radius: height / 2
            rotation: 45
            color: sign.ink
            antialiasing: true
        }
        Rectangle {
            x: 2.5 - width / 2
            y: 6.5 - height / 2
            width: 7
            height: sign.line
            radius: height / 2
            rotation: -45
            color: sign.ink
            antialiasing: true
        }
    }

    // A magnifying glass: a ring, and a handle down to the right.
    Item {
        anchors.fill: parent
        visible: sign.shape === "search"

        Rectangle {
            width: 10
            height: 10
            radius: 5
            color: "transparent"
            border.width: sign.line
            border.color: sign.ink
            antialiasing: true
        }
        Rectangle {
            x: 10.4 - width / 2
            y: 10.4 - height / 2
            width: 5.5
            height: sign.line
            radius: height / 2
            rotation: 45
            color: sign.ink
            antialiasing: true
        }
    }

    // Two switches, one over the other, as the design draws Control Center's sign: the upper
    // one an outline with its knob at the left, the lower one filled with its knob cut out
    // at the right.
    Canvas {
        id: toggles
        anchors.fill: parent
        visible: sign.shape === "toggles"

        readonly property color ink: sign.ink
        onInkChanged: requestPaint()
        onVisibleChanged: requestPaint()

        // A rounded box as a path.
        function pill(ctx, x, y, w, h) {
            const r = h / 2;
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + w - r, y);
            ctx.arc(x + w - r, y + r, r, -Math.PI / 2, Math.PI / 2, false);
            ctx.lineTo(x + r, y + h);
            ctx.arc(x + r, y + r, r, Math.PI / 2, Math.PI * 3 / 2, false);
            ctx.closePath();
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (!visible) {
                return;
            }
            ctx.fillStyle = sign.ink;
            ctx.strokeStyle = sign.ink;
            ctx.lineWidth = 1.2;
            // The upper one: its outline, and its knob at the left.
            toggles.pill(ctx, 0.6, 0.6, width - 1.2, 4.8);
            ctx.stroke();
            toggles.pill(ctx, 2, 1.5, 5, 3);
            ctx.fill();
            // The lower one: filled, its knob cut out of it at the right.
            toggles.pill(ctx, 0, 7, width, 6);
            ctx.fill();
            ctx.globalCompositeOperation = "destination-out";
            toggles.pill(ctx, width - 7, 8.5, 5, 3);
            ctx.fill();
            ctx.globalCompositeOperation = "source-over";
        }
    }

    // A battery: its case, the knob at its end, and what is left in it.
    Item {
        anchors.fill: parent
        visible: sign.shape === "battery"

        Rectangle {
            id: batteryCase
            width: 22
            height: 12
            radius: 4
            color: "transparent"
            border.width: 1
            border.color: sign.faint
            antialiasing: true

            Rectangle {
                x: 2
                y: 2
                width: Math.max(2, (batteryCase.width - 4) * Math.max(0, Math.min(1, sign.level)))
                height: batteryCase.height - 4
                radius: 2
                color: sign.ink
                antialiasing: true
            }
        }
        Rectangle {
            x: 23.5
            y: 4
            width: 1.5
            height: 4
            radius: 0.75
            color: sign.faint
            antialiasing: true
        }
    }

    // Wi-Fi: a dot at the bottom and three arcs fanning up from it, a quarter turn wide.
    Canvas {
        id: fan
        anchors.fill: parent
        visible: sign.shape === "wifi"

        readonly property color ink: sign.ink
        readonly property int bars: sign.off ? 0 : sign.bars
        readonly property bool off: sign.off
        onInkChanged: requestPaint()
        onBarsChanged: requestPaint()
        onOffChanged: requestPaint()
        onVisibleChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            if (!visible) {
                return;
            }
            // The point the fan opens from, and the angles of its two sides.
            const x = width / 2;
            const y = height - 1.25;
            const from = -Math.PI * 3 / 4;
            const to = -Math.PI / 4;
            const radii = [3.2, 6.9, 10.6];
            ctx.lineCap = "butt";
            ctx.lineWidth = 2.3;
            for (let i = 0; i < 3; i++) {
                ctx.strokeStyle = i < fan.bars ? sign.ink : sign.faint;
                if (i === 0) {
                    // The innermost is a filled wedge down to the point.
                    ctx.fillStyle = fan.bars > 0 ? sign.ink : sign.faint;
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.arc(x, y, radii[0], from, to, false);
                    ctx.closePath();
                    ctx.fill();
                } else {
                    ctx.beginPath();
                    ctx.arc(x, y, radii[i], from, to, false);
                    ctx.stroke();
                }
            }
            if (fan.off) {
                ctx.strokeStyle = sign.ink;
                ctx.lineCap = "round";
                ctx.lineWidth = 1.5;
                ctx.beginPath();
                ctx.moveTo(2.5, 1);
                ctx.lineTo(width - 2.5, height - 1);
                ctx.stroke();
            }
        }
    }

    // A cable: three dots in a row between an arrow head at each end.
    Item {
        anchors.fill: parent
        visible: sign.shape === "wired"

        Repeater {
            model: 2

            Item {
                id: head
                required property int index
                x: index === 0 ? 0 : parent.width - width
                width: 5
                height: 9
                // The second one is the first turned round.
                rotation: index === 0 ? 180 : 0

                Rectangle {
                    x: 2.5 - width / 2
                    y: 2.5 - height / 2
                    width: 7
                    height: sign.line
                    radius: height / 2
                    rotation: 45
                    color: sign.ink
                    antialiasing: true
                }
                Rectangle {
                    x: 2.5 - width / 2
                    y: 6.5 - height / 2
                    width: 7
                    height: sign.line
                    radius: height / 2
                    rotation: -45
                    color: sign.ink
                    antialiasing: true
                }
            }
        }
        Repeater {
            model: 3

            Rectangle {
                required property int index
                x: 6.5 + index * 3 - width / 2
                y: 4.5 - height / 2
                width: 2
                height: 2
                radius: 1
                color: sign.ink
                antialiasing: true
            }
        }
    }
}

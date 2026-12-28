import QtQuick

// Crisp vector icon set drawn on a 24x24 design grid with the canvas API.
// Shell chrome and controls use this instead of depending on a desktop icon
// theme, so every glyph shares the same stroke weight and inherits tokens.
Item {
    id: root

    property string name: "circle"
    // "circle" | "search" | "control" | "wifi" | "wifi-off" | "ethernet"
    // "volume" | "volume-muted" | "battery" | "bluetooth" | "moon" | "sun"
    // "settings" | "play" | "pause" | "next" | "prev" | "power" | "lock"
    // "logout" | "restart" | "info" | "waveos" | "check" | "chevron-right"
    // "chevron-down" | "plus" | "apps" | "folder" | "terminal" | "trash"
    // "download" | "close" | "dots" | "store" | "doc"
    property color color: KitTokens.textPrimary
    property real size: 16
    property real strokeWidth: 1.7
    property real level: 1.0 // battery fill 0..1

    implicitWidth: size
    implicitHeight: size

    onNameChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
    onLevelChanged: canvas.requestPaint()

    function _rr(ctx, x, y, w, h, r) {
        const rr = Math.min(r, w / 2, h / 2);
        ctx.beginPath();
        ctx.moveTo(x + rr, y);
        ctx.lineTo(x + w - rr, y);
        ctx.arcTo(x + w, y, x + w, y + rr, rr);
        ctx.lineTo(x + w, y + h - rr);
        ctx.arcTo(x + w, y + h, x + w - rr, y + h, rr);
        ctx.lineTo(x + rr, y + h);
        ctx.arcTo(x, y + h, x, y + h - rr, rr);
        ctx.lineTo(x, y + rr);
        ctx.arcTo(x, y, x + rr, y, rr);
        ctx.closePath();
    }

    function _line(ctx, x1, y1, x2, y2) {
        ctx.beginPath();
        ctx.moveTo(x1, y1);
        ctx.lineTo(x2, y2);
        ctx.stroke();
    }

    function _poly(ctx, pts, close, fill) {
        ctx.beginPath();
        ctx.moveTo(pts[0], pts[1]);
        for (let i = 2; i < pts.length; i += 2)
            ctx.lineTo(pts[i], pts[i + 1]);
        if (close) ctx.closePath();
        if (fill) ctx.fill(); else ctx.stroke();
    }

    function _circle(ctx, cx, cy, r, fill) {
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, Math.PI * 2);
        if (fill) ctx.fill(); else ctx.stroke();
    }

    function draw(ctx) {
        const c = root.color;
        ctx.lineWidth = root.strokeWidth;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.strokeStyle = c;
        ctx.fillStyle = c;

        switch (root.name) {
        case "search":
            _circle(ctx, 10.5, 10.5, 6.5, false);
            _line(ctx, 15.5, 15.5, 21, 21);
            break;
        case "control":
            _line(ctx, 3, 8, 21, 8);
            _line(ctx, 3, 16, 21, 16);
            ctx.fillStyle = c;
            _circle(ctx, 8, 8, 2.6, false);
            _circle(ctx, 16, 16, 2.6, false);
            break;
        case "wifi":
            ctx.beginPath();
            ctx.moveTo(12, 20.2);
            ctx.arc(12, 19.2, 5.2, Math.PI * 1.25, Math.PI * 1.75);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12, 19.2, 9.5, Math.PI * 1.25, Math.PI * 1.75);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12, 19.2, 13.8, Math.PI * 1.25, Math.PI * 1.75);
            ctx.stroke();
            _circle(ctx, 12, 19.6, 1.3, true);
            break;
        case "wifi-off":
            ctx.beginPath();
            ctx.arc(12, 19.2, 6.2, Math.PI * 1.25, Math.PI * 1.75);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12, 19.2, 11.4, Math.PI * 1.25, Math.PI * 1.75);
            ctx.stroke();
            _circle(ctx, 12, 19.6, 1.3, true);
            _line(ctx, 4, 4, 20, 20);
            break;
        case "ethernet":
            _rr(ctx, 3, 5, 18, 12, 2.5);
            ctx.stroke();
            _line(ctx, 8, 21, 16, 21);
            _line(ctx, 12, 17, 12, 21);
            _line(ctx, 7.5, 11, 16.5, 11);
            break;
        case "volume":
            ctx.beginPath();
            ctx.moveTo(3.5, 9.2);
            ctx.lineTo(7.5, 9.2);
            ctx.lineTo(12.5, 5);
            ctx.lineTo(12.5, 19);
            ctx.lineTo(7.5, 14.8);
            ctx.lineTo(3.5, 14.8);
            ctx.closePath();
            ctx.fill();
            ctx.beginPath();
            ctx.arc(12.5, 12, 4.4, -Math.PI * 0.27, Math.PI * 0.27);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12.5, 12, 8.2, -Math.PI * 0.27, Math.PI * 0.27);
            ctx.stroke();
            break;
        case "volume-muted":
            ctx.beginPath();
            ctx.moveTo(3.5, 9.2);
            ctx.lineTo(7.5, 9.2);
            ctx.lineTo(12.5, 5);
            ctx.lineTo(12.5, 19);
            ctx.lineTo(7.5, 14.8);
            ctx.lineTo(3.5, 14.8);
            ctx.closePath();
            ctx.fill();
            _line(ctx, 16, 9.5, 21, 14.5);
            _line(ctx, 21, 9.5, 16, 14.5);
            break;
        case "battery": {
            _rr(ctx, 2.5, 7.5, 17.5, 9, 2.6);
            ctx.stroke();
            ctx.beginPath();
            _rr(ctx, 21.2, 10.4, 2.1, 3.2, 1.0);
            ctx.fill();
            const lvl = Math.max(0, Math.min(1, root.level));
            if (lvl > 0.04) {
                ctx.beginPath();
                _rr(ctx, 4.5, 9.5, Math.max(1.5, 13.5 * lvl), 5, 1.2);
                ctx.fill();
            }
            break;
        }
        case "bluetooth":
            _poly(ctx, [12, 2.5, 12, 21.5, 17.2, 17, 7, 7.2, 17.2, 7, 7, 17], false, false);
            break;
        case "moon":
            ctx.beginPath();
            ctx.moveTo(15.8, 3.2);
            ctx.bezierCurveTo(9.4, 4.4, 4.8, 9.8, 6.6, 15.6);
            ctx.bezierCurveTo(8.4, 21.0, 15.0, 22.4, 19.8, 18.4);
            ctx.bezierCurveTo(13.0, 19.4, 8.6, 13.2, 11.2, 7.8);
            ctx.bezierCurveTo(12.2, 5.6, 13.6, 4.2, 15.8, 3.2);
            ctx.closePath();
            ctx.fill();
            break;
        case "sun":
        case "brightness":
            _circle(ctx, 12, 12, 3.8, false);
            for (let i = 0; i < 8; ++i) {
                const a = i * Math.PI / 4;
                _line(ctx, 12 + Math.cos(a) * 6.6, 12 + Math.sin(a) * 6.6,
                      12 + Math.cos(a) * 9.4, 12 + Math.sin(a) * 9.4);
            }
            break;
        case "settings": {
            _circle(ctx, 12, 12, 3.2, false);
            _circle(ctx, 12, 12, 6.6, false);
            for (let i = 0; i < 8; ++i) {
                const a = i * Math.PI / 4 + Math.PI / 8;
                _line(ctx, 12 + Math.cos(a) * 6.6, 12 + Math.sin(a) * 6.6,
                      12 + Math.cos(a) * 9.2, 12 + Math.sin(a) * 9.2);
            }
            break;
        }
        case "play":
            _poly(ctx, [8, 5.2, 19, 12, 8, 18.8], true, true);
            break;
        case "pause":
            _rr(ctx, 6.8, 5, 3.6, 14, 1.2); ctx.fill();
            _rr(ctx, 13.6, 5, 3.6, 14, 1.2); ctx.fill();
            break;
        case "next":
            _poly(ctx, [5.5, 5.5, 14.5, 12, 5.5, 18.5], true, true);
            _rr(ctx, 15.8, 5.3, 2.6, 13.4, 1.2); ctx.fill();
            break;
        case "prev":
            _poly(ctx, [18.5, 5.5, 9.5, 12, 18.5, 18.5], true, true);
            _rr(ctx, 5.6, 5.3, 2.6, 13.4, 1.2); ctx.fill();
            break;
        case "power":
            ctx.beginPath();
            ctx.arc(12, 12.8, 7, -Math.PI / 2 + 0.62, Math.PI * 1.5 - 0.62);
            ctx.stroke();
            _line(ctx, 12, 2.8, 12, 11.5);
            break;
        case "lock":
            _rr(ctx, 5, 10.5, 14, 10.5, 2.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12, 10.2, 4.2, Math.PI, 2 * Math.PI);
            ctx.stroke();
            _circle(ctx, 12, 15.6, 1.2, true);
            break;
        case "logout":
            _poly(ctx, [10, 4, 5, 4, 5, 20, 10, 20], false, false);
            _line(ctx, 10, 12, 20, 12);
            _poly(ctx, [16, 8, 20, 12, 16, 16], false, false);
            break;
        case "restart":
            ctx.beginPath();
            ctx.arc(12, 12, 7, -Math.PI * 0.35, Math.PI * 1.15);
            ctx.stroke();
            _poly(ctx, [12.5, 2.8, 16.6, 5.2, 12.4, 7.6], false, false);
            break;
        case "info":
            _circle(ctx, 12, 12, 9, false);
            _line(ctx, 12, 11, 12, 16.8);
            _circle(ctx, 12, 7.6, 1.1, true);
            break;
        case "waveos": {
            const g = ctx.createLinearGradient(3, 3, 21, 21);
            g.addColorStop(0, "#34A2FF");
            g.addColorStop(0.55, "#0A84FF");
            g.addColorStop(1, "#7B5CFF");
            ctx.fillStyle = g;
            _rr(ctx, 2.6, 2.6, 18.8, 18.8, 5.6);
            ctx.fill();
            ctx.fillStyle = "#FFFFFF";
            _poly(ctx, [12, 5.8, 17.6, 12, 12, 18.2, 6.4, 12], true, true);
            ctx.fillStyle = "rgba(10,132,255,0.85)";
            _circle(ctx, 12, 12, 2.2, true);
            break;
        }
        case "check":
            _poly(ctx, [5, 12.6, 9.8, 17.2, 19, 7.2], false, false);
            break;
        case "chevron-right":
            _poly(ctx, [9, 5.5, 15.5, 12, 9, 18.5], false, false);
            break;
        case "chevron-down":
            _poly(ctx, [5.5, 9, 12, 15.5, 18.5, 9], false, false);
            break;
        case "plus":
            _line(ctx, 12, 5, 12, 19);
            _line(ctx, 5, 12, 19, 12);
            break;
        case "close":
            _line(ctx, 6, 6, 18, 18);
            _line(ctx, 18, 6, 6, 18);
            break;
        case "dots":
            _circle(ctx, 5.5, 12, 1.5, true);
            _circle(ctx, 12, 12, 1.5, true);
            _circle(ctx, 18.5, 12, 1.5, true);
            break;
        case "apps":
            _rr(ctx, 4, 4, 6.6, 6.6, 1.8); ctx.fill();
            _rr(ctx, 13.4, 4, 6.6, 6.6, 1.8); ctx.fill();
            _rr(ctx, 4, 13.4, 6.6, 6.6, 1.8); ctx.fill();
            _rr(ctx, 13.4, 13.4, 6.6, 6.6, 1.8); ctx.fill();
            break;
        case "store":
            _poly(ctx, [4, 9, 20, 9, 18.4, 20, 5.6, 20], true, false);
            ctx.beginPath();
            ctx.arc(12, 9, 3.2, Math.PI, 0);
            ctx.stroke();
            break;
        case "folder":
            ctx.beginPath();
            ctx.moveTo(3, 7.5);
            ctx.quadraticCurveTo(3, 5.5, 5, 5.5);
            ctx.lineTo(9.2, 5.5);
            ctx.lineTo(11.2, 7.8);
            ctx.lineTo(19, 7.8);
            ctx.quadraticCurveTo(21, 7.8, 21, 9.8);
            ctx.lineTo(21, 17.5);
            ctx.quadraticCurveTo(21, 19.5, 19, 19.5);
            ctx.lineTo(5, 19.5);
            ctx.quadraticCurveTo(3, 19.5, 3, 17.5);
            ctx.closePath();
            ctx.stroke();
            break;
        case "terminal":
            _rr(ctx, 3, 4.5, 18, 15, 2.8);
            ctx.stroke();
            _poly(ctx, [7.2, 9, 10.4, 12, 7.2, 15], false, false);
            _line(ctx, 12.5, 15.2, 16.5, 15.2);
            break;
        case "trash":
            _line(ctx, 4, 6.8, 20, 6.8);
            _poly(ctx, [9, 6.8, 9.4, 4.2, 14.6, 4.2, 15, 6.8], false, false);
            _poly(ctx, [6.2, 6.8, 7.2, 20, 16.8, 20, 17.8, 6.8], false, false);
            _line(ctx, 10.2, 10.4, 10.2, 16.6);
            _line(ctx, 13.8, 10.4, 13.8, 16.6);
            break;
        case "download":
            _line(ctx, 12, 4, 12, 15);
            _poly(ctx, [8, 11.2, 12, 15.2, 16, 11.2], false, false);
            _poly(ctx, [4.5, 16.5, 4.5, 19.5, 19.5, 19.5, 19.5, 16.5], false, false);
            break;
        case "doc":
            _poly(ctx, [6, 3.5, 14, 3.5, 18.5, 8, 18.5, 20.5, 6, 20.5], true, false);
            _poly(ctx, [14, 3.5, 14, 8, 18.5, 8], false, false);
            break;
        case "circle":
        default:
            _circle(ctx, 12, 12, 7.5, false);
            break;
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.save();
            const k = Math.min(width, height) / 24.0;
            ctx.scale(k, k);
            root.draw(ctx);
            ctx.restore();
        }
    }
}

import QtQuick
import WaveOS.Kit

// Background layer: WaveOS Golden Gate wallpaper (dark & light variants).
Item {
    id: root
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 800

    Binding {
        target: KitTokens
        property: "dark"
        value: Shell.dark
    }
    Binding {
        target: KitTokens
        property: "accentName"
        value: Prefs.accentName
    }
    Binding {
        target: KitTokens
        property: "reducedTransparency"
        value: Prefs.reducedTransparency
    }
    Binding {
        target: KitTokens
        property: "reducedMotion"
        value: Prefs.reducedMotion
    }

    // Base colour behind wallpapers
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: KitTokens.dark ? "#070B18" : "#9CC4F2" }
            GradientStop { position: 0.5; color: KitTokens.dark ? "#161338" : "#D9D7F5" }
            GradientStop { position: 1.0; color: KitTokens.dark ? "#251228" : "#F4D9C4" }
        }
    }

    // Golden Gate photograph wallpaper (default). "golden-gate-dusk" applies a
    // twilight tint; Dark appearance adds a subtle darkening veil.
    Image {
        id: wallpaperPhoto
        visible: Prefs.wallpaper === "golden-gate" || Prefs.wallpaper === "golden-gate-dusk" || (Prefs.wallpaper !== "aurora")
        anchors.fill: parent
        source: "qrc:/qt/qml/WaveOS/FallbackShell/assets/wallpaper-golden-gate.jpg"
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: false
        cache: true
    }

    Rectangle {
        visible: wallpaperPhoto.visible
        anchors.fill: parent
        color: "#08101F"
        opacity: Prefs.wallpaper === "golden-gate-dusk"
            ? 0.48
            : (KitTokens.dark ? 0.40 : 0.0)
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionSpatial; easing.type: Easing.OutCubic } }
    }

    // Subtle top/bottom legibility gradients over the photo
    Rectangle {
        visible: wallpaperPhoto.visible
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.16) }
            GradientStop { position: 0.12; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 0.85; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.16) }
        }
    }

    // "Aurora" procedural wallpaper (alternative)
    Rectangle {
        visible: Prefs.wallpaper === "aurora"
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: KitTokens.dark ? "#070B18" : "#CFE3FF" }
            GradientStop { position: 0.5; color: KitTokens.dark ? "#161338" : "#EADFFF" }
            GradientStop { position: 1.0; color: KitTokens.dark ? "#251228" : "#FFE4CC" }
        }
    }

    Canvas {
        id: wallpaperCanvas
        visible: Prefs.wallpaper === "aurora"
        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const w = width, h = height;
            const dark = KitTokens.dark;

            // Luminous soft-focus color fields
            const blobs = dark ? [
                { x: 0.14, y: 0.22, r: 0.62, c: "48, 104, 255", a: 0.62 },
                { x: 0.80, y: 0.14, r: 0.55, c: "255, 74, 138", a: 0.52 },
                { x: 0.50, y: 0.72, r: 0.64, c: "0, 204, 170", a: 0.40 },
                { x: 0.90, y: 0.82, r: 0.46, c: "255, 170, 32", a: 0.50 },
                { x: 0.06, y: 0.90, r: 0.42, c: "126, 92, 255", a: 0.55 }
            ] : [
                { x: 0.14, y: 0.20, r: 0.62, c: "58, 132, 255", a: 0.50 },
                { x: 0.82, y: 0.14, r: 0.55, c: "255, 106, 158", a: 0.42 },
                { x: 0.50, y: 0.74, r: 0.64, c: "44, 208, 170", a: 0.34 },
                { x: 0.90, y: 0.84, r: 0.46, c: "255, 168, 64", a: 0.46 },
                { x: 0.06, y: 0.90, r: 0.42, c: "142, 108, 255", a: 0.42 }
            ];
            for (const b of blobs) {
                const cx = b.x * w, cy = b.y * h, rad = b.r * Math.max(w, h);
                const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, rad);
                g.addColorStop(0.0, "rgba(" + b.c + "," + b.a + ")");
                g.addColorStop(0.52, "rgba(" + b.c + "," + (b.a * 0.42) + ")");
                g.addColorStop(1.0, "rgba(" + b.c + ",0)");
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, w, h);
            }

            // Flowing translucent ribbon waves near the bottom (Golden Gate)
            const ribbons = dark ? [
                { y: 0.64, amp: 0.07, c: "255,255,255", a: 0.055 },
                { y: 0.72, amp: 0.055, c: "120, 190, 255", a: 0.07 },
                { y: 0.81, amp: 0.045, c: "255, 170, 110", a: 0.06 }
            ] : [
                { y: 0.68, amp: 0.07, c: "255,255,255", a: 0.20 },
                { y: 0.77, amp: 0.05, c: "255, 255, 255", a: 0.14 }
            ];
            for (const rb of ribbons) {
                const y0 = rb.y * h, amp = rb.amp * h;
                ctx.beginPath();
                ctx.moveTo(0, y0);
                for (let x = 0; x <= w; x += 8) {
                    const t = x / w;
                    const yy = y0 + Math.sin(t * Math.PI * 2.1 + rb.y * 9.0) * amp
                                  + Math.sin(t * Math.PI * 5.2 + rb.y * 3.0) * amp * 0.35;
                    ctx.lineTo(x, yy);
                }
                const grad = ctx.createLinearGradient(0, y0 - amp, 0, y0 + amp * 1.4);
                grad.addColorStop(0.0, "rgba(" + rb.c + ",0)");
                grad.addColorStop(0.5, "rgba(" + rb.c + "," + rb.a + ")");
                grad.addColorStop(1.0, "rgba(" + rb.c + ",0)");
                ctx.strokeStyle = grad;
                ctx.lineWidth = 26 + rb.amp * 120;
                ctx.lineCap = "round";
                ctx.stroke();
            }

            // Fine frosted vignette to anchor shell chrome
            const vg = ctx.createRadialGradient(w * 0.5, h * 0.5, Math.min(w, h) * 0.35,
                                                w * 0.5, h * 0.5, Math.max(w, h) * 0.78);
            vg.addColorStop(0.0, "rgba(0,0,0,0)");
            vg.addColorStop(1.0, dark ? "rgba(0,0,0,0.34)" : "rgba(40,30,70,0.12)");
            ctx.fillStyle = vg;
            ctx.fillRect(0, 0, w, h);
        }

        Connections {
            target: KitTokens
            function onDarkChanged() { wallpaperCanvas.requestPaint(); }
        }
    }
}

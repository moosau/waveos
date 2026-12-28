pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as Kit
import QtQuick.Effects
import QtQuick.Particles

// The sky behind a place's weather, as WaveOS's Weather draws one for every kind of weather
// (WaveOS's own drawing of it): a gradient of the sky's colours by day or by night, the
// sun's glow on a clear day, stars on a clear night, clouds drifting, rain or snow falling,
// fog lying in bands, and lightning now and then in a storm. `animated` off draws it still
// (a place's card in the sidebar).
Item {
    id: sky

    // clear, partly, cloudy, rain, snow, fog or storm (forecast.sky()).
    property string kind: "clear"
    property bool night: false
    property bool animated: true
    readonly property bool moving: animated && !Kit.Motion.reduced

    readonly property var colours: {
        const day = {
            clear: ["#0e4f90", "#3376b6", "#62a3e4"],
            partly: ["#3768aa", "#5786c4", "#8bb0dc"],
            cloudy: ["#56687f", "#71839a", "#9aaabd"],
            rain: ["#3b4859", "#55657a", "#76869a"],
            storm: ["#232a37", "#3a4455", "#56627a"],
            snow: ["#6a7e98", "#8597b0", "#b3c1d3"],
            fog: ["#78828f", "#8f98a4", "#adb4bd"]
        };
        const dark = {
            clear: ["#081228", "#122147", "#25386a"],
            partly: ["#0e1830", "#1a2847", "#2f4066"],
            cloudy: ["#191f2c", "#262e3e", "#384356"],
            rain: ["#121822", "#1e2633", "#2f3a4b"],
            storm: ["#0b0e15", "#171c27", "#29303f"],
            snow: ["#1f2838", "#2f3a4f", "#47546d"],
            fog: ["#23282f", "#30363f", "#454c57"]
        };
        return (night ? dark : day)[kind] || (night ? dark.clear : day.clear);
    }
    readonly property bool cloudy: kind !== "clear"
    readonly property bool raining: kind === "rain" || kind === "storm"

    clip: true

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: sky.colours[0] }
            GradientStop { position: 0.45; color: sky.colours[1] }
            GradientStop { position: 1; color: sky.colours[2] }
        }
    }

    // The sun's glow, at the top of a clear or partly cloudy day's sky, half of it above the
    // window, with a faint ring round it. The clear day's blues and how the glow falls off
    // are measured from the design: a warm white, a third at 110
    // points from its middle, 20% at 200, 14% at 270, gone by 450.
    Item {
        visible: !sky.night && (sky.kind === "clear" || sky.kind === "partly")
        x: sky.width * 0.53 - width / 2
        y: -height / 2
        width: Math.max(sky.width, sky.height) * 0.9
        height: width

        Canvas {
            id: glow
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const r = width / 2;
                const g = ctx.createRadialGradient(r, r, 0, r, r, r);
                g.addColorStop(0, "rgba(255,255,255,0.95)");
                g.addColorStop(0.09, "rgba(255,247,235,0.62)");
                g.addColorStop(0.24, "rgba(255,234,207,0.34)");
                g.addColorStop(0.44, "rgba(255,234,207,0.2)");
                g.addColorStop(0.6, "rgba(255,234,207,0.14)");
                g.addColorStop(0.8, "rgba(255,234,207,0.04)");
                g.addColorStop(1, "rgba(255,234,207,0)");
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
                // The halo.
                ctx.beginPath();
                ctx.arc(r, r, r * 0.52, 0, Math.PI * 2);
                ctx.lineWidth = r * 0.05;
                ctx.strokeStyle = "rgba(255,255,255,0.05)";
                ctx.stroke();
            }
            onWidthChanged: requestPaint()
        }
        SequentialAnimation on opacity {
            running: sky.moving && parent.visible
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.86; duration: 5200; easing.type: Kit.Motion.inOutSine }
            NumberAnimation { from: 0.86; to: 1; duration: 5200; easing.type: Kit.Motion.inOutSine }
        }
    }

    // Stars, on a night that is not overcast.
    Item {
        anchors.fill: parent
        visible: sky.night && (sky.kind === "clear" || sky.kind === "partly")
        opacity: sky.kind === "partly" ? 0.5 : 1

        Repeater {
            model: sky.moving ? 70 : 24
            Rectangle {
                id: star
                required property int index
                // A fixed scatter, the same every time.
                readonly property real seed: Math.abs(Math.sin(index * 12.9898 + 4.1) * 43758.5453) % 1
                readonly property real seed2: Math.abs(Math.sin(index * 78.233 + 1.7) * 12345.678) % 1
                x: seed * sky.width
                y: seed2 * seed2 * sky.height * 0.7
                width: seed < 0.15 ? 2.2 : 1.4
                height: width
                radius: width / 2
                color: "white"
                opacity: 0.35 + seed2 * 0.55
                SequentialAnimation on opacity {
                    running: sky.moving && star.visible
                    loops: Animation.Infinite
                    PauseAnimation { duration: star.seed * 3000 }
                    NumberAnimation { to: 0.15; duration: 1400 + star.seed2 * 1600; easing.type: Kit.Motion.inOutSine }
                    NumberAnimation { to: 0.9; duration: 1400 + star.seed * 1600; easing.type: Kit.Motion.inOutSine }
                }
            }
        }
    }

    // Clouds: soft white (or, at night and in rain, grey) shapes, blurred together and
    // drifting slowly across.
    Item {
        id: cloudLayer
        anchors.fill: parent
        visible: sky.cloudy && sky.kind !== "fog"
        opacity: sky.kind === "partly" ? 0.4 : sky.raining ? 0.35 : 0.45

        readonly property color tone: sky.night ? Qt.rgba(0.55, 0.6, 0.7, 1) : sky.raining ? Qt.rgba(0.62, 0.66, 0.72, 1) : "white"
        readonly property int count: sky.kind === "partly" ? 4 : 7

        layer.enabled: visible
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, width / 2), Math.max(1, height / 2))
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 48
            blur: 1
        }

        Repeater {
            model: cloudLayer.count
            Item {
                id: cloud
                required property int index
                readonly property real seed: Math.abs(Math.sin(index * 3.17 + 0.5) * 9973.1) % 1
                readonly property real span: sky.width * (0.35 + seed * 0.3)
                width: span
                height: span * 0.42
                y: (index % 3) * sky.height * 0.11 + seed * sky.height * 0.06 - height * 0.15
                x: -width

                Rectangle { x: 0; y: parent.height * 0.35; width: parent.width; height: parent.height * 0.65; radius: height / 2; color: cloudLayer.tone }
                Rectangle { x: parent.width * 0.18; y: parent.height * 0.08; width: parent.width * 0.38; height: width * 0.8; radius: width / 2; color: cloudLayer.tone }
                Rectangle { x: parent.width * 0.45; y: 0; width: parent.width * 0.32; height: width * 0.9; radius: width / 2; color: cloudLayer.tone }

                NumberAnimation on x {
                    running: sky.moving && cloudLayer.visible
                    loops: Animation.Infinite
                    from: -cloud.width + (cloud.seed + cloud.index / cloudLayer.count) % 1 * (sky.width + cloud.width)
                    to: sky.width
                    duration: Math.max(1, (sky.width + cloud.width) * (110 + cloud.seed * 60))
                }
                Component.onCompleted: if (!sky.moving) x = -width * 0.3 + (seed + index / cloudLayer.count) % 1 * sky.width
            }
        }
    }

    // Fog: pale bands lying across the lower sky, drifting.
    Repeater {
        model: sky.kind === "fog" ? 4 : 0
        Rectangle {
            id: band
            required property int index
            y: sky.height * (0.25 + index * 0.17)
            width: sky.width * 1.6
            height: sky.height * 0.22
            x: -sky.width * 0.3
            opacity: 0.22 + index * 0.05
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: "white" }
                GradientStop { position: 1; color: "transparent" }
            }
            SequentialAnimation on x {
                running: sky.moving
                loops: Animation.Infinite
                NumberAnimation { to: -sky.width * (0.1 + band.index * 0.05); duration: 14000 + band.index * 3000; easing.type: Kit.Motion.inOutSine }
                NumberAnimation { to: -sky.width * 0.4; duration: 14000 + band.index * 3000; easing.type: Kit.Motion.inOutSine }
            }
        }
    }

    // Rain and snow, made only while they fall: a particle system that stops holds its
    // drops where they are.
    Loader {
        anchors.fill: parent
        active: sky.moving && (sky.raining || sky.kind === "snow")
        sourceComponent: sky.kind === "snow" ? snowfall : rainfall
    }
    Component {
        id: rainfall
        Item {
            ParticleSystem { id: rainSystem; anchors.fill: parent }
            ItemParticle {
                system: rainSystem
                delegate: Rectangle {
                    width: 1.3
                    height: 22
                    radius: 0.65
                    rotation: 12
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, sky.night ? 0.35 : 0.5) }
                    }
                }
            }
            Emitter {
                system: rainSystem
                x: -sky.width * 0.1
                y: -30
                width: sky.width * 1.2
                height: 1
                emitRate: sky.kind === "storm" ? 140 : 90
                lifeSpan: 1100
                velocity: PointDirection { x: -170; y: 900; yVariation: 120 }
            }
        }
    }
    Component {
        id: snowfall
        Item {
            ParticleSystem { id: snowSystem; anchors.fill: parent }
            ItemParticle {
                system: snowSystem
                delegate: Rectangle {
                    width: 5
                    height: 5
                    radius: 2.5
                    color: "white"
                    opacity: 0.85
                }
            }
            Emitter {
                system: snowSystem
                y: -10
                width: sky.width
                height: 1
                emitRate: 28
                lifeSpan: 9000
                velocity: PointDirection { y: 80; yVariation: 30; xVariation: 25 }
            }
            Wander {
                system: snowSystem
                xVariance: 40
                pace: 30
            }
        }
    }

    // Lightning in a storm, every few seconds.
    Rectangle {
        id: flash
        anchors.fill: parent
        color: "white"
        opacity: 0
        visible: sky.kind === "storm"
        SequentialAnimation {
            id: strike
            NumberAnimation { target: flash; property: "opacity"; to: 0.35; duration: 60 }
            NumberAnimation { target: flash; property: "opacity"; to: 0.05; duration: 90 }
            NumberAnimation { target: flash; property: "opacity"; to: 0.25; duration: 50 }
            NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 380 }
        }
        Timer {
            running: sky.moving && sky.kind === "storm"
            repeat: true
            interval: 6500
            onTriggered: {
                interval = 4000 + Math.random() * 7000;
                strike.start();
            }
        }
    }
}

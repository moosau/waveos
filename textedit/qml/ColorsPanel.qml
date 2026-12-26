pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// Format > Font > Show Colours (⌃⇧C), WaveOS's Colours panel: its ways of choosing along the
// top (the colour wheel, and the sliders), the colour chosen in a bar under them, then the
// wheel (a disc of every hue, white at the middle, with the brightness under it) or the
// sliders (RGB, HSB or grey scale, each with its number), and the opacity at the foot. The
// colour is the selection's text colour: it shows it, and what is chosen is set on it as it
// is chosen.
PanelWindow {
    id: panel

    required property var host
    readonly property DocumentHandler handler: host.documentHandler

    // The colour, as hue, saturation, brightness and opacity, from 0 to 1.
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    property real alpha: 1
    readonly property color chosen: Qt.hsva(hue, saturation, brightness, alpha)
    // 0 the wheel, 1 the sliders.
    property int mode: 0
    // The sliders: "rgb", "hsb" or "grey".
    property string sliders: "rgb"
    property bool applying: false

    panelTitle: "Colors"
    width: Look.colorsPanelWidth
    height: Look.colorsPanelHeight
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height

    // Shows the selection's colour (or the text's own, black or white, when it has none).
    function takeSelection() {
        if (applying)
            return;
        const c = handler.textColor.valid ? handler.textColor
                : (Tokens.dark ? Tokens.darkColors.graysWhite : Tokens.lightColors.graysBlack);
        if (c.hsvHue >= 0)
            hue = c.hsvHue;
        saturation = c.hsvSaturation;
        brightness = c.hsvValue;
        alpha = c.a;
    }
    // Sets a colour chosen here on the selection.
    function choose(h, s, v, a) {
        hue = h;
        saturation = s;
        brightness = v;
        alpha = a;
        applying = true;
        handler.setTextColor(Qt.hsva(h, s, v, a));
        applying = false;
    }

    onVisibleChanged: if (visible) takeSelection()
    Connections {
        target: panel.handler
        function onFormatChanged() {
            if (panel.visible)
                panel.takeSelection();
        }
    }

    // ---- the ways of choosing -----------------------------------------------------------

    SegmentedControl {
        id: modes

        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.colorsMargin - 4
        width: 2 * Look.colorsModeWidth
        controlSize: Design.Small
        focusPolicy: Qt.NoFocus
        model: [{ symbol: "qrc:/icons/color-wheel.svg" }, { symbol: "qrc:/icons/color-sliders.svg" }]
        currentIndex: panel.mode
        onActivated: (index) => panel.mode = index
    }

    // The colour chosen, over white so its opacity shows.
    Rectangle {
        id: swatch

        x: Look.colorsMargin
        y: modes.y + modes.height + Look.colorsSpacing
        width: parent.width - 2 * Look.colorsMargin
        height: Look.colorsSwatchHeight
        radius: 4
        color: Tokens.lightColors.graysWhite
        border.width: 1
        border.color: panel.colors.labelsQuaternary

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: 3
            color: panel.chosen
        }
    }

    // ---- the colour wheel ----------------------------------------------------------------

    Item {
        id: wheelPage

        visible: panel.mode === 0
        x: Look.colorsMargin
        y: swatch.y + swatch.height + Look.colorsSpacing
        width: parent.width - 2 * Look.colorsMargin
        height: Look.colorsWheelSize + Look.colorsSpacing + brightnessSlider.height

        Canvas {
            id: wheel

            readonly property real radius: width / 2

            anchors.horizontalCenter: parent.horizontalCenter
            width: Look.colorsWheelSize
            height: Look.colorsWheelSize
            antialiasing: true
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const c = radius;
                // Every hue round the edge, counter-clockwise from red at the right...
                const hues = ctx.createConicalGradient(c, c, 0);
                for (let i = 0; i <= 12; ++i)
                    hues.addColorStop(i / 12, Qt.hsva((i / 12) % 1, 1, 1, 1));
                ctx.beginPath();
                ctx.arc(c, c, c, 0, 2 * Math.PI);
                ctx.closePath();
                ctx.fillStyle = hues;
                ctx.fill();
                // ...going white towards the middle...
                const white = ctx.createRadialGradient(c, c, 0, c, c, c);
                white.addColorStop(0, Qt.rgba(1, 1, 1, 1));
                white.addColorStop(1, Qt.rgba(1, 1, 1, 0));
                ctx.fillStyle = white;
                ctx.fill();
                // ...and dark as the brightness is low.
                ctx.fillStyle = Qt.rgba(0, 0, 0, 1 - panel.brightness);
                ctx.fill();
            }
            Connections {
                target: panel
                function onBrightnessChanged() {
                    wheel.requestPaint();
                }
            }

            // Where the colour is on the wheel.
            Rectangle {
                readonly property real angle: panel.hue * 2 * Math.PI
                x: wheel.radius + panel.saturation * wheel.radius * Math.cos(angle) - width / 2
                y: wheel.radius - panel.saturation * wheel.radius * Math.sin(angle) - height / 2
                width: 10
                height: 10
                radius: 5
                color: "transparent"
                border.width: 2
                border.color: panel.brightness > 0.5 ? "black" : "white"
            }

            MouseArea {
                anchors.fill: parent
                function pick(mouse) {
                    const dx = mouse.x - wheel.radius;
                    const dy = mouse.y - wheel.radius;
                    const s = Math.min(1, Math.sqrt(dx * dx + dy * dy) / wheel.radius);
                    const h = (Math.atan2(-dy, dx) / (2 * Math.PI) + 1) % 1;
                    // A colour picked on a black wheel is seen: the brightness comes up.
                    panel.choose(h, s, panel.brightness > 0 ? panel.brightness : 1, panel.alpha);
                }
                onPressed: (mouse) => pick(mouse)
                onPositionChanged: (mouse) => pick(mouse)
            }
        }

        Slider {
            id: brightnessSlider

            y: wheel.height + Look.colorsSpacing
            width: parent.width
            controlSize: Design.Small
            from: 0
            to: 1
            value: panel.brightness
            onMoved: panel.choose(panel.hue, panel.saturation, value, panel.alpha)
        }
    }

    // ---- the sliders ----------------------------------------------------------------------

    Item {
        id: slidersPage

        visible: panel.mode === 1
        x: Look.colorsMargin
        y: swatch.y + swatch.height + Look.colorsSpacing
        width: parent.width - 2 * Look.colorsMargin
        height: wheelPage.height

        PopUpButton {
            id: kindPopUp

            width: parent.width
            controlSize: Design.Small
            focusPolicy: Qt.NoFocus
            model: [displayText]
            displayText: panel.sliders === "rgb" ? "RGB Sliders" : panel.sliders === "hsb" ? "HSB Sliders" : "Grey Scale Slider"
            menu: Menu {
                controlSize: Design.Small
                MenuItem { text: "Grey Scale Slider"; checkable: true; checked: panel.sliders === "grey"; onTriggered: panel.sliders = "grey" }
                MenuItem { text: "RGB Sliders"; checkable: true; checked: panel.sliders === "rgb"; onTriggered: panel.sliders = "rgb" }
                MenuItem { text: "HSB Sliders"; checkable: true; checked: panel.sliders === "hsb"; onTriggered: panel.sliders = "hsb" }
            }
        }

        Column {
            y: kindPopUp.height + Look.colorsSpacing
            width: parent.width
            spacing: Look.colorsSpacing

            Repeater {
                // Each slider: its name, its range, the colour's value on it (0 to 1), and the
                // colour (hue, saturation, brightness, opacity) at a value.
                model: panel.sliders === "rgb" ? [
                    { name: "Red", top: 255, read: c => c.r, write: (c, x) => panel.hsva(Qt.rgba(x, c.g, c.b, c.a)) },
                    { name: "Green", top: 255, read: c => c.g, write: (c, x) => panel.hsva(Qt.rgba(c.r, x, c.b, c.a)) },
                    { name: "Blue", top: 255, read: c => c.b, write: (c, x) => panel.hsva(Qt.rgba(c.r, c.g, x, c.a)) }
                ] : panel.sliders === "hsb" ? [
                    { name: "Hue", top: 360, read: () => panel.hue, write: (c, x) => [x % 1, panel.saturation, panel.brightness, panel.alpha] },
                    { name: "Saturation", top: 100, read: () => panel.saturation, write: (c, x) => [panel.hue, x, panel.brightness, panel.alpha] },
                    { name: "Brightness", top: 100, read: () => panel.brightness, write: (c, x) => [panel.hue, panel.saturation, x, panel.alpha] }
                ] : [
                    { name: "Brightness", top: 100, read: () => panel.brightness, write: (c, x) => [panel.hue, 0, x, panel.alpha] }
                ]

                ChannelRow {}
            }
        }
    }

    // ---- the opacity ----------------------------------------------------------------------

    ChannelRow {
        x: Look.colorsMargin
        y: wheelPage.y + wheelPage.height + Look.colorsSpacing
        width: parent.width - 2 * Look.colorsMargin
        modelData: ({ name: "Opacity", top: 100, read: () => panel.alpha,
                      write: (c, x) => [panel.hue, panel.saturation, panel.brightness, x] })
    }

    // A colour as [hue, saturation, brightness, opacity]; a grey keeps the hue there was.
    function hsva(c) {
        return [c.hsvHue >= 0 ? c.hsvHue : hue, c.hsvSaturation, c.hsvValue, c.a];
    }

    // A slider of the colour's: its name over it, its number (0 to `top`) beside it.
    component ChannelRow: Item {
        id: row

        required property var modelData
        readonly property real value: (panel.chosen, modelData.read(panel.chosen))

        function set(x) {
            const v = modelData.write(panel.chosen, Math.max(0, Math.min(1, x)));
            panel.choose(v[0], v[1], v[2], v[3]);
        }

        width: parent ? parent.width : 0
        height: Look.colorsRowHeight

        Text {
            text: row.modelData.name
            color: panel.colors.labelsSecondary
            font.pixelSize: 11
        }
        Slider {
            y: 14
            width: parent.width - field.width - Look.colorsSpacing
            controlSize: Design.Small
            from: 0
            to: 1
            value: row.value
            onMoved: row.set(value)
        }
        TextField {
            id: field

            anchors.right: parent.right
            y: 12
            width: Look.colorsFieldWidth
            controlSize: Design.Small
            horizontalAlignment: TextInput.AlignRight
            validator: IntValidator { bottom: 0; top: row.modelData.top }
            text: Math.round(row.value * row.modelData.top)
            onEditingFinished: row.set(parseInt(text) / row.modelData.top)
        }
    }
}

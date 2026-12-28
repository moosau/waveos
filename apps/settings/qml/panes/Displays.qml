import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Displays, as WaveOS lays it out: a band across the top
// with a picture of each display, the wallpaper on it, and a notch under the one chosen;
// then, for that one, Use as and its resolutions, its refresh rate and its rotation, each
// as KScreen has them; and Arrange..., Night Shift... and help under them. Extend and
// mirror are one desktop. Separate gives the chosen screen a desktop of its own, with its
// own keyboard, pointer and pen. Brightness and Color profile are KWin's, through KScreen.
Pane {
    id: pane
    title: "Displays"

    property var screens: []
    property var status: ({})
    property var devices: []
    property string selectedName: ""
    property var arrangement: []
    // A choice that would close the separate screen, waiting to be confirmed.
    property string pendingMode: ""
    property int ticks: 0

    readonly property bool separate: (status.mode || "extend") === "separate"
    readonly property bool separateRunning: status.state === "running"
    readonly property var selectedScreen: screens.find(screen => screen.name === selectedName) || screens[0] || ({})

    // Use as, as WaveOS words it, with WaveOS's separate screen.
    readonly property var modes: {
        const other = screens.find(screen => screen.name !== selectedScreen.name)
        return [
            { name: "Extended display", value: "extend" },
            { name: "Mirror for " + (other ? labelOf(other) : "the other display"), value: "mirror" },
            { name: "Separate screen", value: "separate" }
        ]
    }
    // The chosen display's modes (System.outputModes), read when it is chosen and after a
    // change.
    property var output: ({})
    property bool allResolutions: false
    readonly property var outputModes: output.modes || []
    readonly property var currentMode: outputModes.find(mode => mode.id === output.current) || ({})
    readonly property var preferredMode: outputModes.find(mode => mode.id === output.preferred) || currentMode
    // Its sizes, largest first; as WaveOS lists them, only those the shape of its own unless
    // all are asked for.
    readonly property var sizes: {
        const seen = {}
        const list = []
        for (const mode of outputModes) {
            const key = mode.width + "x" + mode.height
            if (seen[key])
                continue
            seen[key] = true
            const shaped = preferredMode.width > 0 && Math.abs(mode.width / mode.height - preferredMode.width / preferredMode.height) < 0.01
            if (allResolutions || shaped || key === currentMode.width + "x" + currentMode.height)
                list.push({ width: mode.width, height: mode.height })
        }
        return list.sort((one, other) => other.width - one.width || other.height - one.height)
    }
    // The refresh rates of its size, fastest first.
    readonly property var rates: outputModes
        .filter(mode => mode.width === currentMode.width && mode.height === currentMode.height)
        .sort((one, other) => other.refresh - one.refresh)
        .map(mode => ({ name: hertz(mode.refresh), value: mode.id }))

    function hertz(refresh) {
        return (Math.abs(refresh - Math.round(refresh)) < 0.05 ? Math.round(refresh) : refresh.toFixed(2)) + " Hertz"
    }
    function isCurrent(size) {
        return size.width === currentMode.width && size.height === currentMode.height
    }
    function readOutput() {
        output = selectedName ? system.outputModes(selectedName) : ({})
    }
    onSelectedNameChanged: readOutput()
    // A size chosen: its mode nearest the refresh rate it has now.
    function chooseSize(width, height) {
        let best = null
        for (const mode of outputModes) {
            if (mode.width === width && mode.height === height
                    && (!best || Math.abs(mode.refresh - currentMode.refresh) < Math.abs(best.refresh - currentMode.refresh)))
                best = mode
        }
        if (best)
            setMode(best.id)
    }
    function setMode(id) {
        output = Object.assign({}, output, { current: id })
        system.setOutputMode(selectedName, id)
        settle.restart()
    }

    // Keyboards and pens are plugged in less often than screens, and looking for them
    // takes longer, so they are looked for on every fourth reading.
    function reload() {
        system.readScreens(ticks % 4 === 0)
        ticks++
    }

    Connections {
        target: system
        function onScreensRead(displays, read, found, withDevices) {
            pane.screens = displays
            pane.status = read
            if (withDevices)
                pane.devices = found
            if (!pane.screens.some(screen => screen.name === pane.selectedName))
                pane.selectedName = (pane.screens.find(screen => !screen.primary && !screen.builtIn)
                                     || pane.screens.find(screen => !screen.primary)
                                     || pane.screens[0] || {}).name || ""
            pane.arrange()
        }
    }

    function choices(kind) {
        return [{ name: "None", value: "" }].concat(
            devices.filter(device => device.kind === kind)
                   .map(device => ({ name: device.name, value: device.id })))
    }

    function apply(mode) {
        pendingMode = ""
        // A separate screen goes on the selected display, unless that is the laptop's
        // own: then on the first monitor.
        const chosen = screens.find(item => item.name === selectedName)
        const screen = chosen && !chosen.builtIn ? chosen : screens.find(item => !item.builtIn)
        const output = screen ? screen.name : ""
        status = Object.assign({}, status, { mode: mode })
        system.setDisplayMode(mode, output)
        // Changing takes a few seconds; the picture follows as soon as it has.
        settle.restart()
    }

    Timer {
        id: settle
        interval: 1500
        onTriggered: {
            pane.reload()
            pane.readOutput()
        }
    }

    function labelOf(screen) {
        return screen.label || screen.name || ""
    }

    // The screens, scaled to fit the stage, in the same arrangement the desktop uses. A
    // screen that mirrors another sits on it, a little to one side, so both can be seen.
    function arrange() {
        if (screens.length === 0 || stage.width < 1) {
            arrangement = []
            return
        }
        let minX = screens[0].x
        let minY = screens[0].y
        let maxX = screens[0].x + screens[0].width
        let maxY = screens[0].y + screens[0].height
        for (const screen of screens) {
            minX = Math.min(minX, screen.x)
            minY = Math.min(minY, screen.y)
            maxX = Math.max(maxX, screen.x + screen.width)
            maxY = Math.max(maxY, screen.y + screen.height)
        }
        const spanW = Math.max(1, maxX - minX)
        const spanH = Math.max(1, maxY - minY)
        const availW = stage.width - 48
        const availH = stage.height - 32
        const scale = Math.min(availW / spanW, availH / spanH)
        const usedW = spanW * scale
        const usedH = spanH * scale
        const originX = (stage.width - usedW) / 2
        const originY = 16 + (availH - usedH) / 2
        const placed = []
        let stacked = 0
        for (let i = 0; i < screens.length; i++) {
            const screen = screens[i]
            const shift = screen.mirrors ? 10 * ++stacked : 0
            placed.push({
                name: screen.name,
                title: labelOf(screen),
                number: i + 1,
                x: originX + (screen.x - minX) * scale + shift,
                y: originY + (screen.y - minY) * scale + shift,
                w: Math.max(72, screen.width * scale - 4),
                h: Math.max(48, screen.height * scale - 4)
            })
        }
        arrangement = placed
    }

    Timer {
        interval: 3000
        running: pane.visible
        repeat: true
        onTriggered: pane.reload()
    }

    Component.onCompleted: reload()

    // The band across the top, the pane's whole width under the toolbar: each display's
    // picture and name, side by side in the middle, and a notch in its lower edge under
    // the one chosen. Clicking one chooses it.
    Item {
        id: band
        x: -Tokens.formLooks.contentPadding[3]
        width: pane.width
        height: Look.displayBandHeight

        Rectangle {
            anchors.fill: parent
            color: Tokens.colors.fillsOpaqueTertiary
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Tokens.colors.separatorVibrant
        }

        Row {
            id: deviceRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Look.displayDeviceGap

            Repeater {
                model: pane.screens

                Item {
                    id: device
                    required property var modelData
                    readonly property bool laptop: !!modelData.builtIn
                    // The screen's own shape, landscape unless it is turned.
                    readonly property real aspect: modelData.width > 0 ? modelData.height / modelData.width : 9 / 16
                    readonly property real screenWidth: laptop ? Look.displayLaptopWidth : Look.displayMonitorWidth
                    readonly property real screenHeight: Math.round(screenWidth * aspect)

                    width: Math.max(laptop ? Look.displayLaptopBase : screenWidth, deviceName.implicitWidth)
                    height: band.height

                    // The screen: a dark bezel round the wallpaper, rounded at the top (a
                    // laptop's lid) or all round (a monitor's).
                    Rectangle {
                        id: screen
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.displayDeviceBottom - height - (device.laptop ? Look.displayLaptopBaseHeight : Look.displayStandHeight)
                        width: device.screenWidth
                        height: device.screenHeight
                        radius: 4
                        color: "#1d1d1f"
                        border.width: 1
                        border.color: Tokens.dark ? "#55ffffff" : "#33000000"

                        Image {
                            anchors.fill: parent
                            anchors.margins: device.laptop ? 3 : 2.5
                            anchors.bottomMargin: device.laptop ? 5 : 2.5
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 2 * width
                            asynchronous: true
                            source: {
                                const path = wallpapers.picture(wallpapers.current, Tokens.dark)
                                return path ? encodeURI("file://" + path) : ""
                            }
                        }
                    }
                    // A laptop's base, wider than its lid; a monitor's stand.
                    Rectangle {
                        visible: device.laptop
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: screen.y + screen.height
                        width: Look.displayLaptopBase
                        height: Look.displayLaptopBaseHeight
                        radius: height / 2
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#c9c9cc" }
                            GradientStop { position: 1; color: "#8e8e93" }
                        }
                    }
                    Rectangle {
                        visible: !device.laptop
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: screen.y + screen.height
                        width: Math.round(device.screenWidth * 0.3)
                        height: Look.displayStandHeight
                        color: "#3a3a3c"
                    }
                    Text {
                        id: deviceName
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.displayNameTop
                        text: pane.labelOf(device.modelData)
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.bodyEmphasized
                    }
                    // The notch under the chosen one, in the colour of the window below.
                    Shape {
                        visible: device.modelData.name === pane.selectedScreen.name
                        x: (parent.width - Look.displayNotchWidth) / 2
                        y: band.height - Look.displayNotchHeight
                        width: Look.displayNotchWidth
                        height: Look.displayNotchHeight + 1
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: Look.background
                            strokeColor: Tokens.colors.separatorVibrant
                            strokeWidth: 1
                            startX: 0
                            startY: Look.displayNotchHeight + 0.5
                            PathLine { x: Look.displayNotchWidth / 2; y: 0.5 }
                            PathLine { x: Look.displayNotchWidth; y: Look.displayNotchHeight + 0.5 }
                        }
                    }
                    TapHandler {
                        onTapped: pane.selectedName = device.modelData.name
                    }
                }
            }
        }
    }

    // Use as, then the sizes it can show, the one it has marked; Show all resolutions.
    Group {
        Setting {
            visible: pane.screens.length > 1 || pane.separateRunning
            title: "Use as"
            Picker {
                id: modePicker
                choices: pane.modes
                value: pane.pendingMode || pane.status.mode || "extend"
                onChosen: value => {
                    if (value === (pane.status.mode || "extend")) {
                        pane.pendingMode = ""
                        return
                    }
                    // Everything open on the separate screen closes with it: asked first.
                    if (pane.separateRunning && value !== "separate") {
                        pane.pendingMode = value
                        turnOff.open()
                    } else {
                        pane.apply(value)
                    }
                }
            }
        }
        Item {
            visible: pane.sizes.length > 0
            width: parent.width
            height: resolutions.height + Look.rowControlPadding

            Column {
                id: resolutions
                y: Look.rowControlPadding / 2
                width: parent.width

                Repeater {
                    model: pane.sizes

                    Item {
                        id: size
                        required property var modelData
                        required property int index
                        readonly property bool chosen: pane.isCurrent(modelData)
                        width: resolutions.width
                        height: Look.resolutionRowHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            visible: size.chosen
                            color: Tokens.colors.fillsOpaqueSecondary
                        }
                        Rectangle {
                            visible: !size.chosen && size.index > 0 && !pane.isCurrent(pane.sizes[size.index - 1])
                            x: Look.resolutionInset
                            width: parent.width - 2 * Look.resolutionInset
                            height: 1
                            color: Tokens.colors.separatorVibrant
                        }
                        Text {
                            x: Look.resolutionInset
                            anchors.verticalCenter: parent.verticalCenter
                            text: size.modelData.width + " \u00d7 " + size.modelData.height
                                + (size.modelData.width === pane.preferredMode.width && size.modelData.height === pane.preferredMode.height ? " (Default)" : "")
                            color: Tokens.colors.labelsPrimary
                            font: Tokens.bodyRegular
                        }
                        TapHandler {
                            onTapped: pane.chooseSize(size.modelData.width, size.modelData.height)
                        }
                    }
                }
            }
        }
        Setting {
            visible: pane.outputModes.length > 0
            title: "Show all resolutions"
            Switch {
                controlSize: Look.switchSize
                checked: pane.allResolutions
                onToggled: pane.allResolutions = checked
            }
        }
    }

    // Its brightness, which KWin dims it to (or the display sets itself, where it can), and
    // the colour profile it is shown through: the ICC profiles installed, or the standard.
    Group {
        visible: pane.outputModes.length > 0
        Setting {
            title: "Brightness"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.formLooks.trailingSpacing

                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/symbols/display-low.svg"
                    size: 13
                    color: Tokens.colors.labelsSecondary
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.volumeWidth
                    // Never quite dark: a screen at nothing could not be seen to turn it up.
                    from: 0.1
                    to: 1
                    value: pane.output.brightness ?? 1
                    onMoved: {
                        pane.output = Object.assign({}, pane.output, { brightness: value })
                        system.setOutputBrightness(pane.selectedName, value)
                    }
                }
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/symbols/display.svg"
                    size: 16
                    color: Tokens.colors.labelsSecondary
                }
            }
        }
        Setting {
            title: "Color profile"
            Picker {
                choices: [{ name: "Standard (sRGB)", value: "" }].concat(system.colorProfiles())
                value: pane.output.colorProfile || ""
                onChosen: value => {
                    pane.output = Object.assign({}, pane.output, { colorProfile: value })
                    system.setOutputColorProfile(pane.selectedName, value)
                }
            }
        }
    }

    Group {
        visible: pane.rates.length > 0
        Setting {
            title: "Refresh rate"
            Picker {
                choices: pane.rates
                value: pane.output.current || ""
                onChosen: value => pane.setMode(value)
            }
        }
    }

    Group {
        visible: pane.outputModes.length > 0
        Setting {
            title: "Rotation"
            Picker {
                choices: [
                    { name: "Standard", value: "normal" },
                    { name: "90\u00b0", value: "right" },
                    { name: "180\u00b0", value: "inverted" },
                    { name: "270\u00b0", value: "left" }
                ]
                value: pane.output.rotation || "normal"
                onChosen: value => {
                    pane.output = Object.assign({}, pane.output, { rotation: value })
                    system.setOutputRotation(pane.selectedName, value)
                    settle.restart()
                }
            }
        }
    }
    // Asked before a separate screen that is running is turned off: the kit's alert.
    Alert {
        id: turnOff
        parent: T.Overlay.overlay
        title: "Turn off the separate screen?"
        message: "Every app open on it closes, and anything not saved there is lost."
        buttons: ["Cancel", "Turn Off"]
        defaultButton: 0
        destructiveButton: 1
        onButtonClicked: index => {
            if (index === 1)
                pane.apply(pane.pendingMode)
        }
        // Cancelled, or closed with Escape: the choice is dropped.
        onClosed: pane.pendingMode = ""
    }

    Group {
        title: "Separate screen"
        visible: pane.separate || pane.status.chosen === "separate"

        Setting {
            title: "Keyboard"
            Picker {
                choices: pane.choices("keyboard")
                value: pane.status.keyboard || ""
                onChosen: value => {
                    system.assignSecondScreenDevice("keyboard", value)
                    pane.reload()
                }
            }
        }
        Setting {
            title: "Mouse or touchpad"
            Picker {
                choices: pane.choices("pointer")
                value: pane.status.pointer || ""
                onChosen: value => {
                    system.assignSecondScreenDevice("pointer", value)
                    pane.reload()
                }
            }
        }
        Setting {
            title: "Pen tablet"
            Picker {
                choices: pane.choices("pen")
                value: pane.status.pen || ""
                onChosen: value => {
                    system.assignSecondScreenDevice("pen", value)
                    pane.reload()
                }
            }
        }
        Setting {
            title: "Pen pressure"
            visible: pane.separateRunning && !!pane.status.pen
            value: pane.status.pressure === "yes" ? "On" : "Not available"
        }
    }

    // As WaveOS ends Displays: its buttons at the right under the boxes, Night Shift...
    // (which opens Night Shift's page) and help; with more than one display, Arrange...
    Footer {
        help: "Choose a display above to set it. Extended and mirrored displays share one desktop; a separate screen has a desktop of its own, with the keyboard, pointer and pen given to it. Arrange shows where the displays are, one beside another."

        PushButton {
            visible: pane.screens.length > 1
            text: "Arrange\u2026"
            onClicked: arrangeSheet.open()
        }
        PushButton {
            text: "Night Shift\u2026"
            onClicked: pane.openPane("Night Shift")
        }
    }

    // Arrange...: the displays as the desktop places them, the chosen one in the accent
    // colour. A screen that mirrors another sits on it, a little to one side.
    Sheet {
        id: arrangeSheet

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        onOpened: pane.arrange()

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: "The displays as they are placed. Choose one to set it."
                color: Tokens.colors.labelsPrimary
                font: Tokens.bodyRegular
            }
            Item {
                id: stage
                width: parent.width
                height: Look.displayStageHeight
                onWidthChanged: pane.arrange()

                Repeater {
                    model: pane.arrangement

                    Rectangle {
                        id: tile
                        required property var modelData
                        readonly property bool chosen: modelData.name === pane.selectedName
                        x: modelData.x
                        y: modelData.y
                        width: modelData.w
                        height: modelData.h
                        radius: Tokens.formLooks.groupRadius / 1.5
                        color: chosen ? Tokens.colors.accent : Tokens.colors.windowBackground
                        border.width: chosen ? 0 : 1
                        border.color: Tokens.colors.labelsQuinary

                        Behavior on x { NumberAnimation { duration: Motion.control; easing.type: Motion.outCubic } }
                        Behavior on y { NumberAnimation { duration: Motion.control; easing.type: Motion.outCubic } }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            spacing: 2

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: tile.modelData.number
                                color: tile.chosen ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary
                                font: Tokens.title1Regular
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                visible: tile.height > 64
                                text: tile.modelData.title
                                elide: Text.ElideRight
                                color: tile.chosen ? Tokens.colors.labelsWhite : Tokens.colors.labelsSecondary
                                font: Tokens.subheadlineRegular
                            }
                        }

                        TapHandler {
                            onTapped: pane.selectedName = tile.modelData.name
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: arrangeSheet.close()
            }
        }
    }
}
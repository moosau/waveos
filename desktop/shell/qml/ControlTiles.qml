import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

// The catalog instantiates the same tile in the grid, gallery and drag preview.
QtObject {
    id: tiles
    required property var controller

    // One of the three signs under what is playing.
    component PlaySign: Item {
        id: sign
        property string kind: ""
        property int size: ControlMetrics.controlSkipSign
        // How faint it is with nothing to play: measured on the design, play comes out 165 and the skips 94 where the tile is 31.
        property real idle: ControlMetrics.controlSkipIdle
        signal tapped

        width: 40
        height: 40
        opacity: nowPlaying.available ? 1 : sign.idle

        ControlGlyph {
            anchors.centerIn: parent
            kind: sign.kind
            size: sign.size
            ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
            scale: press.pressed ? 0.86 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: press.pressed ? D.Motion.instant : D.Motion.control
                    easing.type: D.Motion.outCubic
                }
            }
        }
        D.ActionArea {
            id: press
            label: sign.kind === "backward" ? qsTr("Previous track") : sign.kind === "forward" ? qsTr("Next track") : nowPlaying.playing ? qsTr("Pause") : qsTr("Play")
            enabled: nowPlaying.available
            onClicked: sign.tapped()
        }
    }
    // A slider tile, as Display and Sound are on the design: its name at the top left, a
    // thin track with no knob, the part up to its value filled, and a sign at each end.
    // Pressing the name opens the module out (opened), where it has more to show.
    component LevelTile: ControlTile {
        id: level
        property string label: ""
        property string lowGlyph: ""
        property string highGlyph: ""
        property int lowSign: ControlMetrics.controlDisplayLowSign
        property int highSign: ControlMetrics.controlDisplayHighSign
        property real lowX: ControlMetrics.controlDisplayLowX
        property real highX: ControlMetrics.controlDisplayHighX
        property real trackStart: ControlMetrics.controlDisplayTrackStart
        property real trackEnd: ControlMetrics.controlDisplayTrackEnd
        // What the machine says it is, 0 to 1.
        property real value: 0
        property bool opens: false
        // What the track shows: the value, or while dragged, where the pointer is, so it
        // does not wait on the machine.
        property real shown: value
        signal moved(real value)
        signal lowTapped

        width: ControlMetrics.controlWidth
        height: ControlMetrics.controlUnit
        radius: ControlMetrics.controlSliderRadius
        pressable: false

        Accessible.role: Accessible.Slider
        Accessible.name: label
        Accessible.description: Math.round(shown * 100) + "%"
        Accessible.onIncreaseAction: adjust(0.05)
        Accessible.onDecreaseAction: adjust(-0.05)
        function adjust(step) {
            if (!onGlass)
                moved(Math.max(0, Math.min(1, value + step)));
        }
        function setAt(x) {
            const wanted = Math.max(0, Math.min(1, x / levelTrack.width));
            level.shown = wanted;
            level.moved(wanted);
        }

        Text {
            id: levelLabel
            x: ControlMetrics.controlLabelX
            y: ControlMetrics.controlLabelY
            text: level.label
            color: ControlMetrics.controlLabelInk
            font: ControlMetrics.controlLabel
            D.ActionArea {
                label: level.label
                anchors.margins: -6
                enabled: level.opens
                onClicked: level.opened()
            }
        }
        Item {
            width: 28
            height: 28
            x: level.lowX - width / 2
            y: ControlMetrics.controlTrackMiddle - height / 2
            ControlGlyph {
                anchors.centerIn: parent
                kind: level.lowGlyph
                size: level.lowSign
                ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
            }
            D.ActionArea {
                label: level.label
                onClicked: level.lowTapped()
            }
        }
        Item {
            id: levelTrack
            x: level.trackStart
            width: parent.width - x - level.trackEnd
            y: ControlMetrics.controlTrackMiddle - height / 2
            height: levelDrag.pressed ? ControlMetrics.controlTrackHeld
                : levelDrag.containsMouse ? ControlMetrics.controlTrackOver : ControlMetrics.controlTrack
            Behavior on height {
                NumberAnimation {
                    duration: D.Motion.instant
                    easing.type: D.Motion.outCubic
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: ControlMetrics.controlTrackBack
            }
            Rectangle {
                width: Math.max(parent.height, parent.width * level.shown)
                height: parent.height
                radius: height / 2
                color: ControlMetrics.controlTrackFill
                visible: level.shown > 0
            }
        }
        // Taller than the track, so it is easy to take hold of.
        MouseArea {
            id: levelDrag
            x: levelTrack.x
            width: levelTrack.width
            y: ControlMetrics.controlTrackMiddle - height / 2
            height: 28
            hoverEnabled: true
            preventStealing: true
            onPressed: mouse => level.setAt(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) {
                    level.setAt(mouse.x);
                }
            }
            // Let go, the track follows the machine again.
            onReleased: level.shown = Qt.binding(() => level.value)
            onCanceled: level.shown = Qt.binding(() => level.value)
            onWheel: wheel => {
                if (wheel.angleDelta.y) level.adjust(wheel.angleDelta.y > 0 ? 0.05 : -0.05);
            }
        }
        ControlGlyph {
            x: parent.width - level.highX - width / 2
            y: ControlMetrics.controlTrackMiddle - height / 2
            kind: level.highGlyph
            size: level.highSign
            ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
        }
    }

    // The controls. Each is made where it is shown: in the grid, in the edit panel, and
    // under the pointer while dragged, at the size of the place it is given. A loader
    // holding an action says which it is (its `kind`).

    // Wi-Fi where the machine has it, with the network it is on, as WaveOS shows it; and
    // where it has none, the cable: Ethernet, with the wired symbol the menu bar shows and
    // the connection's name. The disc turns it on and off; the name opens the list.
    readonly property Component networkControl: Component {
        ControlToggle {
            glyph: !network.wifiPresent ? (network.wired ? "ethernet" : "network")
                : network.wifiOn && network.networkingOn ? "wifi" : "wifi-off"
            title: tiles.controller.controlName("network")
            detail: {
                if (!network.networkingOn) {
                    return "Off";
                }
                if (!network.wifiPresent) {
                    if (!network.wired) {
                        return "Not Connected";
                    }
                    // A name the system made up for the cable (netplan-enp0s3, Wired
                    // connection 1) says nothing; then only that it is connected.
                    const name = network.wiredName;
                    return name.length === 0 || name.startsWith("netplan-") || /^Wired connection/.test(name)
                        ? "Connected" : name;
                }
                if (!network.wifiOn) {
                    return "Off";
                }
                return network.wifiName.length > 0 ? network.wifiName : "Not Connected";
            }
            active: network.networkingOn && (network.wifiOn || !network.wifiPresent)
            opens: true
            onOpened: tiles.controller.openDetail("network")
            onTapped: {
                if (!network.wifiPresent) {
                    network.networkingOn = !network.networkingOn;
                } else if (!network.networkingOn) {
                    network.networkingOn = true;
                    network.wifiOn = true;
                } else {
                    network.wifiOn = !network.wifiOn;
                }
            }
        }
    }

    // Bluetooth, through BlueZ: on or off, and the paired devices when opened. With no
    // adapter it stays, faint, saying so, as WaveOS's Bluetooth does on a computer without one.
    readonly property Component bluetoothControl: Component {
        ControlToggle {
            glyph: "bluetooth"
            title: "Bluetooth"
            detail: !bluetooth.available ? "Not Available" : bluetooth.powered ? "On" : "Off"
            active: bluetooth.available && bluetooth.powered
            unavailable: !bluetooth.available
            opens: true
            onOpened: tiles.controller.openDetail("bluetooth")
            onTapped: {
                if (bluetooth.available) {
                    bluetooth.setPowered(!bluetooth.powered);
                } else if (round) {
                    tiles.controller.openDetail("bluetooth");
                }
            }
        }
    }

    // Focus: Do Not Disturb, the one Focus WaveOS has (the notification server keeps it,
    // Notifications.cpp). Off it says only its name; on, the moon is lit indigo and it
    // says which Focus is on, as WaveOS's does.
    readonly property Component focusControl: Component {
        ControlToggle {
            glyph: "focus"
            title: "Focus"
            detail: notifications.doNotDisturb ? "On" : ""
            active: notifications.doNotDisturb
            signOn: ControlMetrics.controlFocusSignOn
            opens: true
            onOpened: tiles.controller.openDetail("focus")
            onTapped: notifications.doNotDisturb = !notifications.doNotDisturb
        }
    }

    // The power mode, changed by pressing; or only the battery, where the machine has no
    // modes to choose from.
    readonly property Component batteryControl: Component {
        ControlToggle {
            id: power
            readonly property bool modes: battery.profiles.length > 0
            glyph: "battery"
            level: battery.present ? battery.percent / 100 : 1
            // Names short enough to be read whole: a control's name is never cut.
            title: power.modes ? "Power" : "Battery"
            detail: !power.modes ? battery.percent + "%"
                : battery.profile === "power-saver" ? "Low Power"
                : battery.profile === "performance" ? "High Power" : "Automatic"
            active: power.modes && battery.profile !== "balanced" && battery.profile.length > 0
            onTapped: {
                if (!power.modes) {
                    tiles.controller.openSettings("Battery");
                    return;
                }
                const order = ["balanced", "power-saver", "performance"].filter(p => battery.profiles.indexOf(p) >= 0);
                if (order.length > 0) {
                    battery.profile = order[(order.indexOf(battery.profile) + 1) % order.length];
                }
            }
        }
    }

    // The keyboard layout typed with (InputSources), its short name in the disc: pressed,
    // the next one, as the menu bar's input menu switches. With one layout only, the
    // keyboard's Settings, where more are added.
    readonly property Component inputControl: Component {
        ControlToggle {
            readonly property var source: inputSources.sources.length > 0
                ? inputSources.sources[Math.min(inputSources.current, inputSources.sources.length - 1)] : null
            glyph: "keyboard"
            badge: source ? source.label : ""
            title: "Keyboard"
            detail: source ? source.name : "Not Set"
            onTapped: {
                if (inputSources.sources.length > 1) {
                    inputSources.select((inputSources.current + 1) % inputSources.sources.length);
                } else {
                    tiles.controller.openSettings("Keyboard");
                }
            }
        }
    }

    // An action, or a thing switched on and off, with nothing more to it: its sign, and
    // two across its name. Which one is the `kind` of the loader holding it.
    readonly property Component actionControl: Component {
        ControlToggle {
            readonly property string kind: parent && parent.kind !== undefined ? parent.kind : ""
            glyph: tiles.controller.glyphOf(kind)
            title: tiles.controller.controlName(kind)
            detail: tiles.controller.stateOf(kind)
            active: tiles.controller.isOn(kind)
            // Dark Mode's sign is black on white when on, as WaveOS's (ControlMetrics.controlAppearanceSignOn).
            signOn: kind === "appearance" ? ControlMetrics.controlAppearanceSignOn : ControlMetrics.controlSignOn
            onTapped: tiles.controller.act(kind)
        }
    }

    // What is playing, in any app that says. With nothing playing it says so, as WaveOS's
    // does, and its signs are faint.
    readonly property Component playingControl: Component {
        ControlTile {
            width: 2 * ControlMetrics.controlUnit + ControlMetrics.controlGap
            height: 2 * ControlMetrics.controlUnit + ControlMetrics.controlGap
            radius: ControlMetrics.controlLargeRadius
            pressable: false

            D.SquircleRect {
                id: artPlace
                x: ControlMetrics.controlDiscInset
                y: ControlMetrics.controlDiscInset
                width: ControlMetrics.controlArt
                height: ControlMetrics.controlArt
                radius: ControlMetrics.controlArtRadius
                color: ControlMetrics.controlArtEmpty
                visible: art.status !== Image.Ready
            }
            Image {
                id: art
                anchors.fill: artPlace
                source: nowPlaying.present ? nowPlaying.artUrl : ""
                sourceSize: Qt.size(2 * ControlMetrics.controlArt, 2 * ControlMetrics.controlArt)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            // The picture's corners are rounded by cutting it to this shape.
            D.SquircleRect {
                id: artShape
                anchors.fill: artPlace
                radius: ControlMetrics.controlArtRadius
                visible: false
                // Always drawn into a texture: one turned on only once the picture had come
                // was not taken up by the effect, which then drew nothing.
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: artPlace
                source: art
                maskEnabled: true
                maskSource: artShape
                visible: art.status === Image.Ready
            }

            // What is playing, or that nothing is: measured on the design, its capitals from 15 points in and 74.5
            // down, white at 0.9; the artist under it as a toggle's second line.
            Text {
                id: playingName
                x: ControlMetrics.controlPlayingX
                y: ControlMetrics.controlPlayingY
                width: parent.width - 2 * ControlMetrics.controlPlayingX
                elide: Text.ElideRight
                text: nowPlaying.present && nowPlaying.title.length > 0 ? nowPlaying.title : "Not Playing"
                textFormat: Text.PlainText
                color: ControlMetrics.controlPlayingInk
                font: ControlMetrics.controlPlayingName
            }
            Text {
                x: ControlMetrics.controlPlayingX
                y: playingName.y + ControlMetrics.controlDetailY - ControlMetrics.controlNameY
                width: parent.width - 2 * ControlMetrics.controlPlayingX
                elide: Text.ElideRight
                visible: nowPlaying.present && nowPlaying.artist.length > 0
                text: nowPlaying.artist
                textFormat: Text.PlainText
                color: ControlMetrics.controlDetailInk
                font: ControlMetrics.controlDetail
            }

            // The signs' middles, measured on the design: 111 points down
            // the tile, and 29.5, 71 and 111 points in.
            PlaySign {
                kind: nowPlaying.playing ? "pause" : "play"
                size: ControlMetrics.controlPlaySign
                idle: ControlMetrics.controlPlayIdle
                x: ControlMetrics.controlPlayX - width / 2
                y: ControlMetrics.controlPlayMiddle - height / 2
                onTapped: nowPlaying.playPause()
            }
            PlaySign {
                kind: "backward"
                x: ControlMetrics.controlBackwardX - width / 2
                y: ControlMetrics.controlPlayMiddle - height / 2
                onTapped: nowPlaying.previous()
            }
            PlaySign {
                kind: "forward"
                x: ControlMetrics.controlForwardX - width / 2
                y: ControlMetrics.controlPlayMiddle - height / 2
                onTapped: nowPlaying.next()
            }
        }
    }

    // Display: the screen's brightness, a small sun at the start of the track and a large
    // one at its end, as the design's Control Center has it; measured on the design: the small sun's middle 23 points in, the large one's 24 from the
    // end, the track from 36 points in to 38 from the end. Not offered when no screen's
    // brightness can be set. Its name opens Dark Mode and Night Shift.
    readonly property Component displayControl: Component {
        LevelTile {
            label: "Display"
            lowGlyph: "display-low"
            highGlyph: "display"
            value: brightness.level
            opens: true
            onOpened: tiles.controller.openDetail("display")
            onMoved: value => brightness.setLevel(value)
        }
    }

    // Keyboard Brightness, where the keyboard is lit (UPower): the same slider as Display's.
    readonly property Component keyboardLightControl: Component {
        LevelTile {
            label: "Keyboard Brightness"
            lowGlyph: "keyboard"
            highGlyph: "keyboard"
            lowSign: ControlMetrics.controlDisplayLowSign - 2
            value: systemControls.keyboardLight
            onMoved: value => systemControls.setKeyboardLight(value)
        }
    }

    // Sound: the volume, on a thin track with no knob. The speaker at its start turns the
    // sound off and on. Measured on the design: the speaker
    // 16.3 to 26 points in, the track from 34; at the end the output button (Look.
    // controlOutput…), which here opens the outputs to choose from, as its name does.
    readonly property Component soundControl: Component {
        LevelTile {
            label: "Sound"
            lowGlyph: machine.muted || machine.volume <= 0 ? "volume-muted" : "volume-low"
            highGlyph: "volume-high"
            lowSign: ControlMetrics.controlSoundLowSign
            highSign: ControlMetrics.controlSoundHighSign
            lowX: ControlMetrics.controlSoundLowX
            highX: ControlMetrics.controlOutputHighX
            trackStart: ControlMetrics.controlSoundTrackStart
            trackEnd: ControlMetrics.controlOutputTrackEnd
            value: machine.volume
            opens: true
            onOpened: tiles.controller.openDetail("sound")
            onMoved: value => machine.setVolume(value)
            onLowTapped: machine.setMuted(!machine.muted)

            Rectangle {
                x: parent.width - ControlMetrics.controlOutputX - width / 2
                y: ControlMetrics.controlTrackMiddle - height / 2
                width: ControlMetrics.controlOutputDisc
                height: ControlMetrics.controlOutputDisc
                radius: width / 2
                color: ControlMetrics.controlDiscOff
                scale: outputPress.pressed ? 0.9 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: outputPress.pressed ? D.Motion.instant : D.Motion.control
                        easing.type: D.Motion.outCubic
                    }
                }

                ControlGlyph {
                    anchors.centerIn: parent
                    kind: "audio-output"
                    size: ControlMetrics.controlOutputSign
                    ink: ControlMetrics.controlColors.labelsVibrantPrimaryAlpha
                }
                D.ActionArea {
                    id: outputPress
                    label: qsTr("Sound output")
                    anchors.margins: -4
                    onClicked: tiles.controller.openDetail("sound")
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Keyboard, as WaveOS has it: how keys repeat, Keyboard Shortcuts, and the input sources
// typed with. KWin reads the repeat from
// kcminputrc as it changes, and the layouts from kxkbrc when told.
Pane {
    id: pane
    title: "Keyboard"

    readonly property string file: "kcminputrc"
    readonly property bool repeats: prefs.revision >= 0 && prefs.read(file, "Keyboard", "KeyRepeat", "repeat") === "repeat"
    // Key repeat rate's stops, as WaveOS's: Off at the far left, then repeats a second from
    // slow to fast.
    readonly property var rates: [0, 2, 5, 10, 15, 25, 40, 60]
    readonly property int rateStep: {
        if (!repeats)
            return 0;
        const rate = prefs.revision >= 0 ? Number(prefs.read(file, "Keyboard", "RepeatRate", 25)) : 25;
        let best = 1;
        for (let i = 1; i < rates.length; ++i) {
            if (Math.abs(rates[i] - rate) < Math.abs(rates[best] - rate))
                best = i;
        }
        return best;
    }

    // A slider under its name, half the box wide, as WaveOS puts Keyboard's two side by
    // side.
    component Half: Column {
        property string title
        default property alias control: holder.data
        width: (parent.width - Look.keyboardSliderGap) / 2
        spacing: 8
        Text {
            text: parent.title
            color: Tokens.colors.labelsPrimary
            font: Tokens.bodyRegular
        }
        Item {
            id: holder
            width: parent.width
            height: childrenRect.height
        }
    }

    Group {
        Item {
            width: parent.width
            height: sliders.height + 2 * Look.rowControlPadding

            Row {
                id: sliders
                y: Look.rowControlPadding
                width: parent.width
                spacing: Look.keyboardSliderGap

                Half {
                    title: "Key repeat rate"
                    Range {
                        width: parent.width
                        low: "Off  Slow"
                        high: "Fast"
                        from: 0
                        to: pane.rates.length - 1
                        whole: true
                        ticks: pane.rates.length
                        value: pane.rateStep
                        onMoved: value => {
                            prefs.write(pane.file, "Keyboard", "KeyRepeat", value > 0 ? "repeat" : "nothing");
                            if (value > 0)
                                prefs.write(pane.file, "Keyboard", "RepeatRate", pane.rates[value]);
                        }
                    }
                }
                // WaveOS puts Long at the left: the slider runs from a long delay to a short one.
                Half {
                    title: "Delay until repeat"
                    Range {
                        width: parent.width
                        enabled: pane.repeats
                        low: "Long"
                        high: "Short"
                        from: -1000
                        to: -150
                        whole: true
                        // As WaveOS marks Delay until repeat: six steps.
                        ticks: 6
                        value: -(prefs.revision >= 0 ? prefs.read(pane.file, "Keyboard", "RepeatDelay", 600) : 600)
                        onMoved: value => prefs.write(pane.file, "Keyboard", "RepeatDelay", -value)
                    }
                }
            }
        }
    }

    // WaveOS's second box: the keyboard's brightness, where it has a light (UPower's), and
    // at its end Keyboard Shortcuts…, at the right, which opens the shortcuts' page. (Its
    // Globe key and light sensor rows have nothing on this computer to set.)
    Component.onCompleted: machine.readKeyboardLight()
    Group {
        Setting {
            visible: machine.keyboardLightMax > 0
            title: "Keyboard brightness"
            Slider {
                width: Look.volumeWidth
                from: 0
                to: Math.max(1, machine.keyboardLightMax)
                stepSize: 1
                value: machine.keyboardLight
                onMoved: machine.setKeyboardLight(Math.round(value))
            }
        }
        Setting {
            title: ""
            PushButton {
                text: "Keyboard Shortcuts…"
                onClicked: pane.openPane("Keyboard Shortcuts")
            }
        }
    }

    Group {
        title: "Text Input"

        Setting {
            title: "Input Sources"
            Row {
                spacing: Tokens.formLooks.trailingSpacing
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: keyboard.layouts.length === 0 ? "" : keyboard.layouts[0].name + (keyboard.layouts.length > 1 ? " and " + (keyboard.layouts.length - 1) + " more" : "")
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
                PushButton {
                    text: "Edit…"
                    onClicked: sources.open()
                }
            }
        }
    }

    // Edit…: the input sources, the first used when you log in; ⌥ Super K goes between them.
    Sheet {
        id: sources

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: "Input Sources"
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Group {
                Repeater {
                    model: keyboard.layouts

                    Setting {
                        required property var modelData
                        required property int index
                        title: modelData.name
                        subtitle: index === 0 ? "Used when you log in" : ""

                        Row {
                            spacing: 8
                            PushButton {
                                visible: index > 0
                                text: "Use First"
                                onClicked: keyboard.makeFirst(index)
                            }
                            PushButton {
                                visible: keyboard.layouts.length > 1
                                text: "Remove"
                                onClicked: keyboard.remove(index)
                            }
                        }
                    }
                }
            }
            Note {
                text: "With more than one input source, hold Super and ⌥ and press K to switch between them. The one in use shows in the menu bar."
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing
                PushButton {
                    text: "Add Input Source…"
                    onClicked: layoutChooser.open()
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "Done"
                    onClicked: sources.close()
                }
            }
        }
    }
    Chooser {
        id: layoutChooser
        title: "Add Input Source"
        hint: "Search languages and layouts"
        items: keyboard.available.map(entry => ({ name: entry.name, detail: entry.variant ? entry.layout + " · " + entry.variant : entry.layout, value: entry }))
        onChosen: value => keyboard.add(value.layout, value.variant)
    }

    Footer {
        help: "Key repeat rate sets how fast a key held down repeats, and Delay until repeat how long it waits before it starts. Keyboard Shortcuts lists the keys that do things across the system."
    }
}

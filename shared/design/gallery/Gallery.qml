pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// Every control of WaveOS.Design in every state the kit draws, at every size, light on the
// left and dark on the right. The grids follow the kit's own pages, so a screenshot can
// be laid beside its pictures: the light side sits on the kit's canvas colour, the dark
// side on WaveOS's dark window.
Window {
    id: window

    // "buttons", "toggles" (the switch, checkbox and radio button), or "controls" (the
    // second set; "controls-<section>" for one part of it: see ControlsPage.qml).
    required property string page

    title: "WaveOS.Design — " + page
    visible: true
    width: panels.implicitWidth
    height: panels.implicitHeight
    color: Tokens.kitSectionFill

    Row {
        id: panels

        Panel {
            dark: false
            page: window.page
        }
        Panel {
            dark: true
            page: window.page
        }
    }

    // One appearance's half of the window.
    component Panel: Rectangle {
        id: panel

        property bool dark
        property string page

        implicitWidth: content.implicitWidth + 2 * 24
        implicitHeight: content.implicitHeight + 2 * 24
        color: dark ? Tokens.darkColors.windowBackground : Tokens.kitSectionFill

        Column {
            id: content

            x: 24
            y: 24
            spacing: 16

            Caption {
                dark: panel.dark
                text: panel.dark ? "Dark (on WaveOS's dark window)" : "Light (on the kit's canvas, #F5F5F5)"
                heading: true
            }
            ButtonsPage {
                visible: panel.page === "buttons"
                dark: panel.dark
            }
            TogglesPage {
                visible: panel.page === "toggles"
                dark: panel.dark
            }
            ControlsPage { visible: panel.page.startsWith("controls"); page: panel.page; dark: panel.dark }
            ContainersPage { visible: panel.page.startsWith("containers") || panel.page === "form"; page: panel.page; dark: panel.dark }
        }
    }

    component Caption: Text {
        property bool dark
        property bool heading: false

        color: (dark ? Tokens.darkColors : Tokens.lightColors).labelsSecondary
        font: heading ? Tokens.title3Emphasized : Tokens.subheadlineRegular
    }

    // A fixed place in a grid, with its control centred in it.
    component Cell: Item {
        width: 80
        height: 32
    }

    // The kit's Push Button page: a column for each style, rows for each state, in four
    // groups (window in use or not; checked or not). Then the focus ring, and the sizes.
    component ButtonsPage: Column {
        id: buttons

        property bool dark
        // The styles in the order of the kit's page.
        readonly property var styles: [PushButton.Neutral, PushButton.Colored, PushButton.Secondary,
            PushButton.Destructive, PushButton.Preferred, PushButton.BorderlessBezel, PushButton.Borderless]
        readonly property var styleNames: ["Neutral", "Colored", "Secondary", "Destructive", "Preferred",
            "Bezel on", "Borderless"]
        readonly property var groups: [
            { title: "Window in use, off", active: true, on: false },
            { title: "Window in use, on (checked)", active: true, on: true },
            { title: "Other window, off", active: false, on: false },
            { title: "Other window, on (checked)", active: false, on: true }
        ]
        readonly property var states: ["Idle", "Clicked", "Disabled"]
        readonly property var sizes: [Design.Mini, Design.Small, Design.Medium, Design.Large, Design.XL]
        readonly property var sizeNames: ["Mini", "Small", "Medium", "Large", "XL"]

        spacing: 6

        Row {
            Item { width: 120; height: 1 }
            Repeater {
                model: buttons.styleNames
                Caption {
                    required property string modelData
                    width: 80
                    dark: buttons.dark
                    text: modelData
                }
            }
        }

        Repeater {
            model: buttons.groups

            Column {
                id: group

                required property var modelData

                Caption { dark: buttons.dark; text: group.modelData.title; heading: true }
                Repeater {
                    model: buttons.states

                    Row {
                        id: stateRow

                        required property string modelData

                        Caption {
                            width: 120
                            height: 32
                            verticalAlignment: Text.AlignVCenter
                            dark: buttons.dark
                            text: stateRow.modelData
                        }
                        Repeater {
                            model: buttons.styles

                            Cell {
                                id: buttonCell

                                required property int modelData

                                PushButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Label"
                                    style: buttonCell.modelData
                                    dark: buttons.dark
                                    windowActive: group.modelData.active
                                    checkable: group.modelData.on
                                    checked: group.modelData.on
                                    down: stateRow.modelData === "Clicked"
                                    enabled: stateRow.modelData !== "Disabled"
                                }
                            }
                        }
                    }
                }
            }
        }

        Caption { dark: buttons.dark; text: "Keyboard focus"; heading: true }
        Row {
            Caption {
                width: 120
                height: 32
                verticalAlignment: Text.AlignVCenter
                dark: buttons.dark
                text: "Focused"
            }
            Repeater {
                model: buttons.styles

                Cell {
                    id: focusCell

                    required property int modelData

                    PushButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Label"
                        style: focusCell.modelData
                        dark: buttons.dark
                        windowActive: true
                        focusRingVisible: true
                    }
                }
            }
        }

        Caption { dark: buttons.dark; text: "Sizes"; heading: true }
        Repeater {
            model: buttons.sizes

            Row {
                id: sizeRow

                required property int modelData
                required property int index

                Caption {
                    width: 120
                    height: 44
                    verticalAlignment: Text.AlignVCenter
                    dark: buttons.dark
                    text: buttons.sizeNames[sizeRow.index]
                }
                Repeater {
                    model: buttons.styles

                    Item {
                        id: sizeCell

                        required property int modelData

                        width: 80
                        height: 44

                        PushButton {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Label"
                            style: sizeCell.modelData
                            controlSize: sizeRow.modelData
                            dark: buttons.dark
                            windowActive: true
                            // Bezel on shows its bezel only when checked.
                            checkable: sizeCell.modelData === PushButton.BorderlessBezel
                            checked: checkable
                        }
                    }
                }
            }
        }

        // Not the kit's: a push button's symbol (a Glyph name, or any image in one colour
        // through icon.source), alone or before the text; WaveOS's Back is the lone chevron.
        Caption { dark: buttons.dark; text: "Symbols (WaveOS)"; heading: true }
        Row {
            spacing: 16

            Caption {
                width: 104
                height: 32
                verticalAlignment: Text.AlignVCenter
                dark: buttons.dark
                text: "Glyph, icon"
            }
            PushButton { style: PushButton.Borderless; glyph: "chevronLeft"; dark: buttons.dark; windowActive: true }
            PushButton { style: PushButton.Borderless; glyph: "chevronLeft"; text: "Back"; dark: buttons.dark; windowActive: true }
            PushButton { glyph: "chevronRight"; text: "Next"; dark: buttons.dark; windowActive: true }
            PushButton { style: PushButton.Preferred; glyph: "check"; text: "Done"; dark: buttons.dark; windowActive: true }
            Glyph { anchors.verticalCenter: parent.verticalCenter; name: "chevronDown"; size: 13; color: buttons.dark ? Tokens.darkColors.labelsSecondary : Tokens.lightColors.labelsSecondary }
        }
    }

    // The kit's Toggles page: the switch, checkbox and radio button, each as off, on and
    // mixed, in the window in use and another, in every state; then every size.
    component TogglesPage: Column {
        id: toggles

        property bool dark
        readonly property var columns: [
            { title: "Off", selection: "off", active: true },
            { title: "On", selection: "on", active: true },
            { title: "Mixed", selection: "mixed", active: true },
            { title: "Off, other", selection: "off", active: false },
            { title: "On, other", selection: "on", active: false },
            { title: "Mixed, other", selection: "mixed", active: false }
        ]
        readonly property var states: ["Idle", "Clicked", "Disabled", "Focused"]
        readonly property var sizes: [Design.Mini, Design.Small, Design.Medium, Design.Large, Design.XL]
        readonly property var sizeNames: ["Mini", "Small", "Medium", "Large", "XL"]

        spacing: 6

        Row {
            Item { width: 120; height: 1 }
            Repeater {
                model: toggles.columns
                Caption {
                    required property var modelData
                    width: 80
                    dark: toggles.dark
                    text: modelData.title
                }
            }
        }

        Caption { dark: toggles.dark; text: "Switch"; heading: true }
        Repeater {
            model: toggles.states.concat(["On/Off marks"])

            Row {
                id: switchRow

                required property string modelData

                Caption {
                    width: 120
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                    dark: toggles.dark
                    text: switchRow.modelData
                }
                Repeater {
                    model: toggles.columns

                    Cell {
                        id: switchCell

                        required property var modelData

                        Switch {
                            anchors.verticalCenter: parent.verticalCenter
                            dark: toggles.dark
                            windowActive: switchCell.modelData.active
                            checked: switchCell.modelData.selection === "on"
                            mixed: switchCell.modelData.selection === "mixed"
                            down: switchRow.modelData === "Clicked"
                            enabled: switchRow.modelData !== "Disabled"
                            focusRingVisible: switchRow.modelData === "Focused"
                            showsStateMarks: switchRow.modelData === "On/Off marks"
                        }
                    }
                }
            }
        }

        Caption { dark: toggles.dark; text: "Checkbox"; heading: true }
        Repeater {
            model: toggles.states

            Row {
                id: checkRow

                required property string modelData

                Caption {
                    width: 120
                    height: 24
                    verticalAlignment: Text.AlignVCenter
                    dark: toggles.dark
                    text: checkRow.modelData
                }
                Repeater {
                    model: toggles.columns

                    Item {
                        id: checkCell

                        required property var modelData

                        width: 80
                        height: 24

                        CheckBox {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Label"
                            dark: toggles.dark
                            windowActive: checkCell.modelData.active
                            tristate: checkCell.modelData.selection === "mixed"
                            checkState: checkCell.modelData.selection === "on" ? Qt.Checked
                                      : checkCell.modelData.selection === "mixed" ? Qt.PartiallyChecked
                                      : Qt.Unchecked
                            down: checkRow.modelData === "Clicked"
                            enabled: checkRow.modelData !== "Disabled"
                            focusRingVisible: checkRow.modelData === "Focused"
                        }
                    }
                }
            }
        }

        Caption { dark: toggles.dark; text: "Radio button"; heading: true }
        Repeater {
            model: toggles.states

            Row {
                id: radioRow

                required property string modelData

                Caption {
                    width: 120
                    height: 24
                    verticalAlignment: Text.AlignVCenter
                    dark: toggles.dark
                    text: radioRow.modelData
                }
                Repeater {
                    model: toggles.columns

                    Item {
                        id: radioCell

                        required property var modelData

                        width: 80
                        height: 24

                        RadioButton {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Label"
                            // Each on its own: not one group that only one can be on in.
                            autoExclusive: false
                            dark: toggles.dark
                            windowActive: radioCell.modelData.active
                            checked: radioCell.modelData.selection === "on"
                            mixed: radioCell.modelData.selection === "mixed"
                            down: radioRow.modelData === "Clicked"
                            enabled: radioRow.modelData !== "Disabled"
                            focusRingVisible: radioRow.modelData === "Focused"
                        }
                    }
                }
            }
        }

        Caption { dark: toggles.dark; text: "Sizes"; heading: true }
        Repeater {
            model: toggles.sizes

            Row {
                id: sizeRow

                required property int modelData
                required property int index

                spacing: 16

                Caption {
                    width: 120 - sizeRow.spacing
                    height: 44
                    verticalAlignment: Text.AlignVCenter
                    dark: toggles.dark
                    text: toggles.sizeNames[sizeRow.index]
                }
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    dark: toggles.dark
                    windowActive: true
                }
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    dark: toggles.dark
                    windowActive: true
                    checked: true
                }
                CheckBox {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    text: "Label"
                    dark: toggles.dark
                    windowActive: true
                    checked: true
                }
                CheckBox {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    text: "Label"
                    dark: toggles.dark
                    windowActive: true
                    tristate: true
                    checkState: Qt.PartiallyChecked
                }
                RadioButton {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    text: "Label"
                    autoExclusive: false
                    dark: toggles.dark
                    windowActive: true
                    checked: true
                }
                RadioButton {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: sizeRow.modelData
                    text: "Label"
                    autoExclusive: false
                    dark: toggles.dark
                    windowActive: true
                }
            }
        }
    }
}

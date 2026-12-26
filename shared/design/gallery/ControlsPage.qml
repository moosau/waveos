pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// The second set of controls in every state the kit draws, laid out as the kit's pages:
// pop-up and pull-down buttons, fields (text, search, combo box), steppers, segmented
// controls, sliders and the dial, progress indicators and scroll bars, and the disclosure
// controls, help button and colour well. `page` is "controls" for all of them, or
// "controls-<section>" for one: popups, fields, steppers, segmented, sliders, progress,
// disclosure.
Column {
    id: gallery

    property bool dark
    property string page: "controls"

    readonly property var sizes: [Design.Mini, Design.Small, Design.Medium, Design.Large, Design.XL]
    readonly property var sizeNames: ["Mini", "Small", "Medium", "Large", "XL"]
    readonly property var states: ["Idle", "Clicked", "Disabled"]

    function shows(section) {
        return gallery.page === "controls" || gallery.page === "controls-" + section;
    }

    spacing: 16

    component Caption: Text {
        property bool heading: false

        color: (gallery.dark ? Tokens.darkColors : Tokens.lightColors).labelsSecondary
        font: heading ? Tokens.title3Emphasized : Tokens.subheadlineRegular
    }

    // A row: its name, then its cells.
    component Line: Row {
        id: line

        property string name
        property real rowHeight: 32
        default property alias cells: holder.data

        Caption {
            width: 120
            height: line.rowHeight
            verticalAlignment: Text.AlignVCenter
            text: line.name
        }
        Row {
            id: holder

            spacing: 16
        }
    }

    // A fixed place in a row, with its control centred upright.
    component Cell: Item {
        property real cellWidth: 140
        property real cellHeight: 32

        width: cellWidth
        height: cellHeight
    }

    // Stand-in for the menu a pop-up button opens (the module's Menu is the real one).
    component SampleMenu: Menu {
        dark: gallery.dark
        MenuItem { text: "Item One"; checkable: true; checked: true }
        MenuItem { text: "Item Two" }
        MenuItem { text: "Item Three" }
    }

    // ------------------------------------------------------------------ pop-up buttons
    Column {
        visible: gallery.shows("popups")
        spacing: 6

        Caption { heading: true; text: "Pop-Up Button / Pulldown Button" }
        Repeater {
            model: gallery.states

            Line {
                id: popRow

                required property string modelData

                name: modelData
                Cell {
                    PopUpButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 100
                        model: ["Label"]
                        dark: gallery.dark
                        held: popRow.modelData === "Clicked"
                        enabled: popRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    PullDownButton {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 100
                        text: "Label"
                        dark: gallery.dark
                        down: popRow.modelData === "Clicked"
                        enabled: popRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    PopUpButton {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label"]
                        toolbar: true
                        dark: gallery.dark
                        held: popRow.modelData === "Clicked"
                        enabled: popRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    PullDownButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Label"
                        toolbar: true
                        dark: gallery.dark
                        down: popRow.modelData === "Clicked"
                        enabled: popRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    cellHeight: 44
                    PopUpButton {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label"]
                        toolbar: true
                        controlSize: Design.XL
                        dark: gallery.dark
                        held: popRow.modelData === "Clicked"
                        enabled: popRow.modelData !== "Disabled"
                    }
                }
            }
        }
        Line {
            name: "Focused"
            Cell {
                PopUpButton { anchors.verticalCenter: parent.verticalCenter; width: 100; model: ["Label"]; dark: gallery.dark; focusRingVisible: true }
            }
            Cell {
                PullDownButton { anchors.verticalCenter: parent.verticalCenter; width: 100; text: "Label"; dark: gallery.dark; focusRingVisible: true }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: popSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Cell {
                    cellHeight: 40
                    PopUpButton { anchors.verticalCenter: parent.verticalCenter; model: ["Label"]; controlSize: popSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 40
                    PullDownButton { anchors.verticalCenter: parent.verticalCenter; text: "Label"; controlSize: popSize.modelData; dark: gallery.dark }
                }
            }
        }
        // The kit's "Pop-Up with Menu": the button at rest with its menu open under it.
        Line {
            name: "With menu"
            rowHeight: 140
            Cell {
                cellHeight: 140
                PopUpButton {
                    id: withMenu

                    y: 0
                    width: 102
                    model: ["Item One", "Item Two", "Item Three"]
                    dark: gallery.dark
                    menu: SampleMenu {}
                    Component.onCompleted: if (gallery.shows("popups")) menu.open()
                }
            }
            Cell {
                cellHeight: 140
                PullDownButton {
                    width: 100
                    text: "Label"
                    dark: gallery.dark
                    menu: SampleMenu {}
                    Component.onCompleted: if (gallery.shows("popups")) menu.open()
                }
            }
        }
    }

    // ------------------------------------------------------------------ fields
    Column {
        visible: gallery.shows("fields")
        spacing: 6

        Caption { heading: true; text: "Text Field / Search Field / Combo Box" }
        Repeater {
            model: ["Idle", "Focused", "Disabled", "Placeholder"]

            Line {
                id: fieldRow

                required property string modelData

                name: modelData
                Cell {
                    TextField {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        dark: gallery.dark
                        text: fieldRow.modelData === "Placeholder" ? "" : "Value"
                        placeholderText: "Placeholder"
                        focusRingVisible: fieldRow.modelData === "Focused"
                        enabled: fieldRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    SearchField {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        dark: gallery.dark
                        text: fieldRow.modelData === "Placeholder" ? "" : "Search"
                        focusRingVisible: fieldRow.modelData === "Focused"
                        enabled: fieldRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    ComboBox {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 100
                        dark: gallery.dark
                        model: ["Value"]
                        focusRingVisible: fieldRow.modelData === "Focused"
                        enabled: fieldRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    SearchField {
                        anchors.verticalCenter: parent.verticalCenter
                        toolbar: true
                        dark: gallery.dark
                        text: fieldRow.modelData === "Placeholder" ? "" : "Value"
                        focusRingVisible: fieldRow.modelData === "Focused"
                        enabled: fieldRow.modelData !== "Disabled"
                    }
                }
                Cell {
                    cellHeight: 44
                    SearchField {
                        anchors.verticalCenter: parent.verticalCenter
                        toolbar: true
                        controlSize: Design.XL
                        dark: gallery.dark
                        text: fieldRow.modelData === "Placeholder" ? "" : "Value"
                        focusRingVisible: fieldRow.modelData === "Focused"
                        enabled: fieldRow.modelData !== "Disabled"
                    }
                }
            }
        }
        Line {
            name: "Button clicked"
            Cell {}
            Cell {}
            Cell {
                ComboBox { anchors.verticalCenter: parent.verticalCenter; width: 100; dark: gallery.dark; model: ["Value"]; indicatorPressed: true }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: fieldSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Cell {
                    cellHeight: 40
                    TextField { anchors.verticalCenter: parent.verticalCenter; width: 120; text: "Value"; controlSize: fieldSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 40
                    SearchField { anchors.verticalCenter: parent.verticalCenter; width: 120; text: "Search"; controlSize: fieldSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 40
                    ComboBox { anchors.verticalCenter: parent.verticalCenter; width: 100; model: ["Value"]; controlSize: fieldSize.modelData; dark: gallery.dark }
                }
            }
        }
    }

    // ------------------------------------------------------------------ steppers
    Column {
        visible: gallery.shows("steppers")
        spacing: 6

        Caption { heading: true; text: "Stepper: No Field / Inside Field / Outside Field / Form" }
        Repeater {
            model: [
                { name: "Default", up: false, down: false, enabled: true, active: true },
                { name: "Clicked - Up", up: true, down: false, enabled: true, active: true },
                { name: "Clicked - Down", up: false, down: true, enabled: true, active: true },
                { name: "Disabled", up: false, down: false, enabled: false, active: true },
                { name: "Other window", up: false, down: false, enabled: true, active: false }
            ]

            Line {
                id: stepRow

                required property var modelData

                name: modelData.name
                Repeater {
                    model: [Stepper.NoField, Stepper.InsideField, Stepper.OutsideField, Stepper.Form]

                    Cell {
                        id: stepCell

                        required property int modelData

                        Stepper {
                            anchors.verticalCenter: parent.verticalCenter
                            style: stepCell.modelData
                            value: 5
                            dark: gallery.dark
                            upPressed: stepRow.modelData.up
                            downPressed: stepRow.modelData.down
                            enabled: stepRow.modelData.enabled
                            windowActive: stepRow.modelData.active
                        }
                    }
                }
            }
        }
        Line {
            name: "Focused (form)"
            Cell {}
            Cell {}
            Cell {}
            Cell {
                Stepper { anchors.verticalCenter: parent.verticalCenter; style: Stepper.Form; value: 5; dark: gallery.dark; focusRingVisible: true }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: stepSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Repeater {
                    model: [Stepper.NoField, Stepper.InsideField, Stepper.OutsideField, Stepper.Form]

                    Cell {
                        id: stepSizeCell

                        required property int modelData

                        cellHeight: 40
                        Stepper {
                            anchors.verticalCenter: parent.verticalCenter
                            style: stepSizeCell.modelData
                            value: 5
                            controlSize: stepSize.modelData
                            dark: gallery.dark
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------ segmented controls
    Column {
        visible: gallery.shows("segmented")
        spacing: 6

        Caption { heading: true; text: "Segmented Control" }
        Repeater {
            model: [
                { name: "Selected 2", sel: 1, pressed: -1, enabled: true, active: true },
                { name: "Selected None", sel: -1, pressed: -1, enabled: true, active: true },
                { name: "Clicked (off)", sel: 1, pressed: 0, enabled: true, active: true },
                { name: "Clicked (on)", sel: 1, pressed: 1, enabled: true, active: true },
                { name: "Disabled", sel: 1, pressed: -1, enabled: false, active: true },
                { name: "Other window", sel: 1, pressed: -1, enabled: true, active: false },
                { name: "Other, clicked", sel: 1, pressed: 1, enabled: true, active: false },
                { name: "Other, disabled", sel: 1, pressed: -1, enabled: false, active: false }
            ]

            Line {
                id: segRow

                required property var modelData

                name: modelData.name
                Cell {
                    cellWidth: 180
                    SegmentedControl {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label", "Label", "Label"]
                        currentIndex: segRow.modelData.sel
                        pressedIndex: segRow.modelData.pressed
                        enabled: segRow.modelData.enabled
                        windowActive: segRow.modelData.active
                        dark: gallery.dark
                    }
                }
                Cell {
                    cellWidth: 140
                    SegmentedControl {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label", "Label", "Label"]
                        toolbar: true
                        currentIndex: segRow.modelData.sel
                        enabled: segRow.modelData.enabled
                        dark: gallery.dark
                    }
                }
                Cell {
                    cellWidth: 140
                    cellHeight: 44
                    SegmentedControl {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label", "Label", "Label"]
                        toolbar: true
                        controlSize: Design.XL
                        currentIndex: segRow.modelData.sel
                        enabled: segRow.modelData.enabled
                        dark: gallery.dark
                    }
                }
            }
        }
        Line {
            name: "Buttons 2 to 8"
            rowHeight: 32
            Repeater {
                model: [2, 5, 8]
                Cell {
                    id: countCell

                    required property int modelData

                    cellWidth: countCell.modelData * 52 + 10
                    SegmentedControl {
                        anchors.verticalCenter: parent.verticalCenter
                        model: Array(countCell.modelData).fill("Label")
                        currentIndex: 0
                        dark: gallery.dark
                    }
                }
            }
        }
        Line {
            name: "Multi-selection"
            Cell {
                cellWidth: 240
                SegmentedControl {
                    anchors.verticalCenter: parent.verticalCenter
                    model: ["Bold", "Italic", "Underline"]
                    multiSelection: true
                    selection: [0, 2]
                    dark: gallery.dark
                }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: segSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Cell {
                    cellWidth: 200
                    cellHeight: 40
                    SegmentedControl {
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Label", "Label", "Label"]
                        currentIndex: 1
                        controlSize: segSize.modelData
                        dark: gallery.dark
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------ sliders
    Column {
        visible: gallery.shows("sliders")
        spacing: 6

        Caption { heading: true; text: "Slider / Slider - Center-biased / Dial" }
        Repeater {
            model: [
                { name: "Idle", pressed: false, enabled: true, active: true },
                { name: "Clicked", pressed: true, enabled: true, active: true },
                { name: "Disabled", pressed: false, enabled: false, active: true },
                { name: "Other window", pressed: false, enabled: true, active: false },
                { name: "Other, clicked", pressed: true, enabled: true, active: false }
            ]

            Line {
                id: sliderRow

                required property var modelData

                name: modelData.name
                Cell {
                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        value: 0.5
                        dark: gallery.dark
                        held: sliderRow.modelData.pressed
                        enabled: sliderRow.modelData.enabled
                        windowActive: sliderRow.modelData.active
                    }
                }
                Cell {
                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        value: 0.5
                        tickMarks: Tokens.sliderTickCount
                        dark: gallery.dark
                        held: sliderRow.modelData.pressed
                        enabled: sliderRow.modelData.enabled
                        windowActive: sliderRow.modelData.active
                    }
                }
                Cell {
                    CenterBiasedSlider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        value: 0.75
                        dark: gallery.dark
                        held: sliderRow.modelData.pressed
                        enabled: sliderRow.modelData.enabled
                        windowActive: sliderRow.modelData.active
                    }
                }
                Cell {
                    CenterBiasedSlider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        value: 0.25
                        tickMarks: Tokens.sliderTickCount
                        dark: gallery.dark
                        held: sliderRow.modelData.pressed
                        enabled: sliderRow.modelData.enabled
                        windowActive: sliderRow.modelData.active
                    }
                }
                Cell {
                    cellWidth: 40
                    Dial {
                        anchors.verticalCenter: parent.verticalCenter
                        value: 0.5
                        dark: gallery.dark
                        held: sliderRow.modelData.pressed
                        enabled: sliderRow.modelData.enabled
                    }
                }
            }
        }
        Line {
            name: "0% / 100%"
            Cell {
                Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 0; dark: gallery.dark }
            }
            Cell {
                Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 1; tickMarks: Tokens.sliderTickCount; dark: gallery.dark }
            }
            Cell {
                Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 0.5; dark: gallery.dark; focusRingVisible: true }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: sliderSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Cell {
                    cellHeight: 40
                    Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 0.3; controlSize: sliderSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 40
                    Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 0.3; tickMarks: Tokens.sliderTickCount; controlSize: sliderSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 40
                    Slider { anchors.verticalCenter: parent.verticalCenter; width: 120; value: 0.3; held: true; tickMarks: Tokens.sliderTickCount; controlSize: sliderSize.modelData; dark: gallery.dark }
                }
                Cell {
                    cellWidth: 40
                    cellHeight: 40
                    Dial { anchors.verticalCenter: parent.verticalCenter; value: 0.3; controlSize: sliderSize.modelData; dark: gallery.dark }
                }
            }
        }
    }

    // ------------------------------------------------------------------ progress, scroll bars
    Column {
        visible: gallery.shows("progress")
        spacing: 6

        Caption { heading: true; text: "Progress: Determinate / Indeterminate / Circular; Scrollbar" }
        Repeater {
            model: [0, 0.1, 0.5, 0.9, 1]

            Line {
                id: progressRow

                required property real modelData

                name: Math.round(modelData * 100) + "%"
                rowHeight: 36
                Cell {
                    cellHeight: 36
                    ProgressBar { anchors.verticalCenter: parent.verticalCenter; width: 100; value: progressRow.modelData; dark: gallery.dark }
                }
                Cell {
                    cellHeight: 36
                    ProgressBar { anchors.verticalCenter: parent.verticalCenter; width: 100; value: progressRow.modelData; controlSize: Design.Small; dark: gallery.dark }
                }
                Cell {
                    cellWidth: 40
                    cellHeight: 36
                    ProgressCircle { anchors.verticalCenter: parent.verticalCenter; value: progressRow.modelData; dark: gallery.dark }
                }
                Cell {
                    cellWidth: 40
                    cellHeight: 36
                    ProgressCircle { anchors.verticalCenter: parent.verticalCenter; value: progressRow.modelData; controlSize: Design.Small; dark: gallery.dark }
                }
            }
        }
        Line {
            name: "Indeterminate"
            rowHeight: 36
            Cell {
                cellHeight: 36
                ProgressBar { anchors.verticalCenter: parent.verticalCenter; width: 100; indeterminate: true; dark: gallery.dark }
            }
            Cell {
                cellHeight: 36
                ProgressBar { anchors.verticalCenter: parent.verticalCenter; width: 100; indeterminate: true; controlSize: Design.Small; dark: gallery.dark }
            }
            Cell {
                cellWidth: 40
                cellHeight: 36
                ProgressCircle { anchors.verticalCenter: parent.verticalCenter; indeterminate: true; dark: gallery.dark }
            }
        }
        Line {
            name: "Scrollbar"
            rowHeight: 80
            Repeater {
                model: [{ size: 0.5, pos: 0 }, { size: 0.25, pos: 0.375 }, { size: 0.125, pos: 0.875 }]

                Cell {
                    id: scrollCell

                    required property var modelData

                    cellWidth: 100
                    cellHeight: 80
                    ScrollBar {
                        orientation: Qt.Vertical
                        height: 64
                        size: scrollCell.modelData.size
                        position: scrollCell.modelData.pos
                        policy: T.ScrollBar.AlwaysOn
                        dark: gallery.dark
                    }
                    ScrollBar {
                        x: 24
                        y: 26
                        orientation: Qt.Horizontal
                        width: 64
                        size: scrollCell.modelData.size
                        position: scrollCell.modelData.pos
                        policy: T.ScrollBar.AlwaysOn
                        dark: gallery.dark
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------ disclosure, help, colour well
    Column {
        visible: gallery.shows("disclosure")
        spacing: 6

        Caption { heading: true; text: "Disclosure Button / Disclosure triangles / Help Button / Color Well" }
        Repeater {
            model: gallery.states

            Line {
                id: discRow

                required property string modelData

                name: modelData
                Cell {
                    cellWidth: 40
                    DisclosureButton { anchors.verticalCenter: parent.verticalCenter; dark: gallery.dark; down: discRow.modelData === "Clicked"; enabled: discRow.modelData !== "Disabled" }
                }
                Cell {
                    cellWidth: 40
                    DisclosureButton { anchors.verticalCenter: parent.verticalCenter; checked: true; dark: gallery.dark; down: discRow.modelData === "Clicked"; enabled: discRow.modelData !== "Disabled" }
                }
                Cell {
                    cellWidth: 40
                    HelpButton { anchors.verticalCenter: parent.verticalCenter; dark: gallery.dark; down: discRow.modelData === "Clicked"; enabled: discRow.modelData !== "Disabled" }
                }
            }
        }
        Line {
            name: "Triangles"
            Repeater {
                model: [DisclosureTriangle.Folder, DisclosureTriangle.Header, DisclosureTriangle.Chevron]

                Row {
                    id: triangles

                    required property int modelData

                    spacing: 8
                    DisclosureTriangle { anchors.verticalCenter: parent.verticalCenter; style: triangles.modelData; dark: gallery.dark }
                    DisclosureTriangle { anchors.verticalCenter: parent.verticalCenter; style: triangles.modelData; checked: true; dark: gallery.dark }
                }
            }
        }
        Line {
            name: "Color Well"
            rowHeight: 36
            Cell {
                cellWidth: 40
                cellHeight: 36
                ColorWell { anchors.verticalCenter: parent.verticalCenter; color: "#ff0000"; dark: gallery.dark }
            }
            Cell {
                cellWidth: 40
                cellHeight: 36
                ColorWell { anchors.verticalCenter: parent.verticalCenter; checked: true; dark: gallery.dark }
            }
            Cell {
                cellWidth: 40
                cellHeight: 36
                ColorWell { anchors.verticalCenter: parent.verticalCenter; color: "#0d6fff"; focusRingVisible: true; dark: gallery.dark }
            }
        }
        Repeater {
            model: gallery.sizes

            Line {
                id: discSize

                required property int modelData
                required property int index

                name: gallery.sizeNames[index]
                rowHeight: 40
                Cell {
                    cellWidth: 40
                    cellHeight: 40
                    DisclosureButton { anchors.verticalCenter: parent.verticalCenter; controlSize: discSize.modelData; dark: gallery.dark }
                }
            }
        }
    }
}

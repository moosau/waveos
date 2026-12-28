pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSettings

Pane {
    id: pane
    title: "Appearance"

    readonly property var accents: Design.accentChoices()
    component ColorPicker: Picker {
        required property string configKey
        required property color currentColor
        choices: [{name: "Automatic", value: ""}].concat(pane.accents.map(
            item => ({name: item.name, value: item.color})))
        value: currentColor.a > 0 ? Design.accentSwatch(currentColor) : ""
        onChosen: value => prefs.write("kdeglobals", "WaveOS", configKey, value)
    }
    readonly property string chosenAccent: Design.accentSwatch(appearance.accent)
    // The colour the pointer is over, by name: it is named in place of the one chosen.
    property string hoveredAccent: ""

    Group {
        Setting {
            title: "Appearance"
            // The pictures and their names, with WaveOS's room above and below them (86
            // in the design).
            height: Look.appearanceRowHeight

            Row {
                // The ring of the one chosen stands a little outside its picture.
                rightPadding: Look.chosenRing
                spacing: Look.lookSpacing

                Choice {
                    name: "Light"
                    chosen: !appearance.automatic && !appearance.dark
                    onPicked: appearance.dark = false
                }
                Choice {
                    name: "Dark"
                    chosen: !appearance.automatic && appearance.dark
                    darkLook: true
                    onPicked: appearance.dark = true
                }
                Choice {
                    name: "Auto"
                    chosen: appearance.automatic
                    both: true
                    onPicked: appearance.automatic = true
                }
            }
        }
        Setting {
            title: "Liquid Glass"
            Column {
                width: Look.sampleWidth
                spacing: 6
                Item {
                    id: sample
                    width: parent.width
                    height: Look.sampleHeight
                    readonly property string path: wallpapers.picture(wallpapers.current, Tokens.dark)
                    readonly property real strength: Design.reducedTransparency ? 1 : appearance.glassOpacity / 100

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: sampleMask
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: Tokens.colors.accent
                    }
                    Image {
                        anchors.fill: parent
                        source: sample.path ? encodeURI("file://" + sample.path) : ""
                        sourceSize: Qt.size(width * 2, height * 2)
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Look.rowHeight
                        color: Look.sectionFill
                        Text {
                            x: Look.rowTextPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Welcome to WaveOS")
                            font: Tokens.headlineRegular
                            color: Tokens.colors.labelsPrimary
                        }
                    }
                    Row {
                        x: 7
                        y: 7
                        spacing: 5
                        Repeater {
                            model: ["share", "menu-copy", "magnifier"]
                            Rectangle {
                                required property string modelData
                                required property int index
                                height: 26
                                width: index === 2 ? 126 : 32
                                radius: height / 2
                                readonly property color base: Tokens.colors.textBackground
                                color: Qt.rgba(base.r, base.g, base.b, 0.54 + 0.46 * sample.strength)
                                border.color: Tokens.colors.sidebarGlass
                                SymbolIcon {
                                    x: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: 16
                                    source: "qrc:/symbols/" + parent.modelData + ".svg"
                                    color: Tokens.colors.labelsPrimary
                                }
                                Text {
                                    visible: parent.index === 2
                                    x: 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: qsTr("Search")
                                    color: Tokens.colors.labelsSecondary
                                    font: Tokens.caption1Regular
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    id: sampleMask
                    width: sample.width
                    height: sample.height
                    radius: Tokens.formLooks.groupRadius
                    visible: false
                    layer.enabled: true
                }
                Range {
                    width: parent.width
                    low: "Clear"
                    high: "Tinted"
                    from: 0
                    to: 100
                    enabled: !Design.reducedTransparency
                    value: Design.reducedTransparency ? 100 : appearance.glassOpacity
                    onMoved: value => appearance.glassOpacity = Math.round(value)
                }
            }
        }
    }

    Group {
        title: "Theme"

        Setting {
            title: "Color"
            // The colours, and under the one chosen its name (61.5 in the design).
            height: Look.accentRowHeight

            Row {
                spacing: Look.accentSpacing

                Repeater {
                    model: pane.accents

                    Item {
                        id: dot
                        required property var modelData
                        readonly property bool chosen: modelData.color === pane.chosenAccent

                        width: Look.accentDot
                        height: Look.accentDot + 17

                        // The ring around the one chosen: a hair's gap, then the accent.
                        Rectangle {
                            anchors.centerIn: colour
                            width: Look.accentDot + 2 * (1 + Look.chosenRing)
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.width: Look.chosenRing
                            border.color: dot.modelData.color
                            visible: dot.chosen
                        }
                        Rectangle {
                            id: colour
                            width: Look.accentDot
                            height: Look.accentDot
                            radius: width / 2
                            color: dot.modelData.color
                            scale: press.pressed ? 0.92 : 1
                        }
                        // Its name, under the one chosen and the one under the pointer.
                        Text {
                            anchors.horizontalCenter: colour.horizontalCenter
                            y: Look.accentDot + 5
                            visible: pane.hoveredAccent === dot.modelData.name || (dot.chosen && pane.hoveredAccent.length === 0)
                            text: dot.modelData.name
                            color: Tokens.colors.labelsSecondary
                            font: Tokens.subheadlineRegular
                        }
                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered)
                                    pane.hoveredAccent = dot.modelData.name;
                                else if (pane.hoveredAccent === dot.modelData.name)
                                    pane.hoveredAccent = "";
                            }
                        }
                        ActionArea {
                            id: press
                            label: dot.modelData.name
                            Accessible.checkable: true
                            Accessible.checked: dot.chosen
                            onClicked: appearance.accent = dot.modelData.color
                        }
                    }
                }
            }
        }
        Setting {
            title: "Text highlight color"
            ColorPicker {
                configKey: "TextHighlight"
                currentColor: Design.highlightColor
            }
        }
        Setting {
            title: "Icon & widget style"
            height: Look.appearanceRowHeight
            Row {
                spacing: Look.accentSpacing
                Repeater {
                    model: ["Default", "Dark", "Clear", "Tinted"]
                    Item {
                        id: styleOption
                        required property string modelData
                        readonly property string key: modelData.toLowerCase()
                        readonly property bool selected: appearance.iconStyle === key
                        width: Look.styleIcon + Look.accentSpacing
                        height: Look.styleIcon + Look.accentDot
                        Rectangle {
                            anchors.centerIn: example
                            width: example.width + 8
                            height: width
                            color: "transparent"
                            radius: Look.lookRadius + 4
                            border.width: Look.chosenRing
                            border.color: Tokens.colors.accent
                            visible: styleOption.selected
                        }
                        Image {
                            id: example
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Look.styleIcon
                            height: width
                            source: "file:///usr/share/waveos/icons/" + (styleOption.key === "dark" ? "dark" : "light") + "/weather.png"
                            opacity: styleOption.key === "clear" ? 0.8 : 1
                            layer.enabled: styleOption.key !== "default"
                            layer.effect: MultiEffect {
                                brightness: styleOption.key === "dark" ? -0.09 : 0
                                saturation: styleOption.key === "clear" ? -1 : 0
                                colorization: styleOption.key === "tinted" ? 0.92 : 0
                                colorizationColor: Tokens.colors.accent
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            text: styleOption.modelData
                            font: Tokens.caption1Regular
                            color: Tokens.colors.labelsPrimary
                        }
                        ActionArea {
                            label: styleOption.modelData
                            Accessible.checkable: true
                            Accessible.checked: styleOption.selected
                            onClicked: appearance.iconStyle = styleOption.key
                        }
                    }
                }
            }
        }
        Setting {
            title: "Folder color"
            ColorPicker {
                configKey: "FolderColor"
                currentColor: Design.folderColor
            }
        }
    }

    // Windows, as WaveOS ends Appearance: the sidebars' size and when scroll bars show,
    // which WaveOS's apps follow (the appearance object), and what a click in a scroll bar's
    // track does, which every app reads from the desktop's settings (kdeglobals).
    Group {
        title: "Windows"

        Setting {
            title: "Sidebar icon size"
            Picker {
                choices: [{ name: "Small", value: "small" }, { name: "Medium", value: "medium" }, { name: "Large", value: "large" }]
                value: appearance.sidebarIconSize
                onChosen: value => appearance.sidebarIconSize = value
            }
        }
    }

    Group {
        Setting {
            title: "Show scroll bars"
            below: [
                RadioButton {
                    text: "When scrolling"
                    checked: appearance.scrollBars !== "always"
                    onToggled: if (checked) appearance.scrollBars = "scrolling"
                },
                RadioButton {
                    text: "Always"
                    checked: appearance.scrollBars === "always"
                    onToggled: if (checked) appearance.scrollBars = "always"
                }
            ]
        }
        Setting {
            id: scrollClick
            readonly property bool byPage: prefs.revision >= 0 && prefs.read("kdeglobals", "KDE", "ScrollbarLeftClickNavigatesByPage", true) !== false
            title: "Click in the scroll bar to"
            below: [
                RadioButton {
                    text: "Jump to the next page"
                    checked: scrollClick.byPage
                    onToggled: if (checked) prefs.write("kdeglobals", "KDE", "ScrollbarLeftClickNavigatesByPage", true)
                },
                RadioButton {
                    text: "Jump to the spot that’s clicked"
                    checked: !scrollClick.byPage
                    onToggled: if (checked) prefs.write("kdeglobals", "KDE", "ScrollbarLeftClickNavigatesByPage", false)
                }
            ]
        }
    }
}

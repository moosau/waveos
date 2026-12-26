import QtQuick
import WaveOS.Design
import WaveOSSettings

// Appearance, as WaveOS has it: Auto, Light or
// Dark in a box of its own; Theme, the colour of controls, selections and highlights in
// every app; and Windows, how large sidebars are, and in a box of its own when scroll
// bars show and what a click in one does. Highlight, icon and folder colours and tinted
// window backgrounds are left out, and so is "Automatically based on mouse or trackpad"
// among the scroll bars' choices: nothing here tells the two apart.
Pane {
    id: pane
    title: "Appearance"

    // WaveOS's accent colours, Blue first: the one the system has until another is chosen.
    // Each is the colour of its dot in the Appearance pane (Multicolor is left out).
    readonly property var accents: [
        { name: "Blue", color: "#0b6ff5" },
        { name: "Purple", color: "#812786" },
        { name: "Pink", color: "#e62d92" },
        { name: "Red", color: "#cb1d35" },
        { name: "Orange", color: "#e96f1c" },
        { name: "Yellow", color: "#f5c327" },
        { name: "Green", color: "#5dc140" },
        { name: "Graphite", color: "#8c8c8c" },
    ]
    // A colour chosen before these were measured counts as the one it was.
    readonly property var formerly: ({
        "#007aff": "#0b6ff5", "#0a84ff": "#0b6ff5", "#0091ff": "#0b6ff5", "#0088ff": "#0b6ff5",
        "#953d96": "#812786", "#f74f9e": "#e62d92", "#e0383e": "#cb1d35", "#f7821b": "#e96f1c",
        "#ffc600": "#f5c327", "#62ba46": "#5dc140", "#989898": "#8c8c8c"
    })
    readonly property string chosenAccent: {
        // None chosen comes as transparent (or, from an older build, invalid): Blue.
        const chosen = appearance.accent.valid && appearance.accent.a > 0 ? String(appearance.accent).toLowerCase() : "#0b6ff5";
        return pane.formerly[chosen] ?? chosen;
    }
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
                    name: "Auto"
                    chosen: appearance.automatic
                    both: true
                    onPicked: appearance.automatic = true
                }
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
            }
        }
    }

    Group {
        title: "Theme"

        Setting {
            title: "Colour"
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
                        TapHandler {
                            id: press
                            onTapped: appearance.accent = dot.modelData.color
                        }
                    }
                }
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

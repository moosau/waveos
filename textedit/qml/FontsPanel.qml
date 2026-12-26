pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// Format > Font > Show Fonts (⌃T), WaveOS's Fonts panel: along the top, beside the
// traffic lights, the collection (All Fonts, English, Fixed Width, Recently Used), the size,
// bold, italic, underline and strikethrough, the text's colour, and a search field; under
// them the collection's families in a sidebar floating on the panel, under their initials,
// each with "Aa" in itself, and the chosen family's typefaces beside it, each set in itself.
// It shows the selection's font and sets what is chosen on it, as the format bar does.
Window {
    id: panel

    required property var host
    readonly property DocumentHandler handler: host.documentHandler
    readonly property Palette colors: Tokens.colors

    property string collection: "all"
    readonly property var collections: [
        { key: "all", name: "All Fonts" },
        { key: "english", name: "English" },
        { key: "fixed", name: "Fixed Width" },
        { key: "recent", name: "Recently Used" }
    ]
    // The family shown on the right: the selection's, or the one clicked.
    property string family: handler.fontFamily
    readonly property var styles: handler.stylesOf(family)
    // The collection's families, narrowed by the search, each with its initial.
    readonly property var families: {
        const wanted = search.text.trim().toLowerCase();
        return handler.familiesIn(collection)
            .filter(name => wanted === "" || name.toLowerCase().indexOf(wanted) >= 0)
            .map(name => ({ name: name, initial: name.charAt(0).toUpperCase() }));
    }

    title: "Fonts"
    flags: Qt.Tool | Qt.FramelessWindowHint
    color: "transparent"
    width: Look.fontsPanelWidth
    height: Look.fontsPanelHeight
    minimumWidth: Look.fontsPanelMinimumWidth
    minimumHeight: Look.fontsPanelMinimumHeight

    // The selection moved: its family is shown.
    Connections {
        target: panel.handler
        function onFormatChanged() {
            if (panel.family !== panel.handler.fontFamily)
                panel.family = panel.handler.fontFamily;
        }
    }

    WindowShadow {
        window: panel
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: panel.host.shadowColor.a
        edge: Tokens.dark ? 0.8 : 0.2
    }

    SquircleRect {
        anchors.fill: parent
        radius: Tokens.windowRadius
        color: panel.colors.windowBackground
        border.width: Tokens.dark ? 1 : 0
        border.color: Tokens.colors.windowRim
    }

    // ---- the top row ----------------------------------------------------------------

    Item {
        id: top

        width: parent.width
        height: Look.fontsBarHeight

        WindowMover {
            anchors.fill: parent
        }
        WindowControls {
            x: Look.controlsX
            anchors.verticalCenter: parent.verticalCenter
            padding: 0
            spacing: Look.controlsSpacing
            minimizable: false
            zoomable: false
        }

        Row {
            x: Look.fontsBarX
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.formatSpacing

            PopUpButton {
                anchors.verticalCenter: parent.verticalCenter
                width: Look.fontsCollectionWidth
                controlSize: Design.Small
                focusPolicy: Qt.NoFocus
                model: [displayText]
                displayText: panel.collections.find(c => c.key === panel.collection).name
                menu: Menu {
                    id: collectionMenu

                    controlSize: Design.Small
                    Instantiator {
                        model: panel.collections
                        delegate: MenuItem {
                            required property var modelData
                            text: modelData.name
                            checkable: true
                            checked: modelData.key === panel.collection
                            onTriggered: panel.collection = modelData.key
                        }
                        onObjectAdded: (index, object) => collectionMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => collectionMenu.removeItem(object)
                    }
                }
            }

            ComboBox {
                id: sizeBox

                anchors.verticalCenter: parent.verticalCenter
                width: Look.sizeComboWidth
                controlSize: Design.Small
                leftPadding: 5
                model: Look.fontSizes
                validator: IntValidator { bottom: 1; top: 999 }
                onAccepted: panel.handler.setFontSize(parseInt(editText))
                Binding {
                    target: sizeBox
                    property: "editText"
                    value: String(panel.handler.fontSize)
                    when: !sizeBox.activeFocus
                }
                menu: Menu {
                    id: sizeMenu

                    controlSize: Design.Small
                    Instantiator {
                        model: Look.fontSizes
                        delegate: MenuItem {
                            required property int modelData
                            text: String(modelData)
                            checkable: true
                            checked: modelData === panel.handler.fontSize
                            onTriggered: panel.handler.setFontSize(modelData)
                        }
                        onObjectAdded: (index, object) => sizeMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => sizeMenu.removeItem(object)
                    }
                }
            }

            SegmentedControl {
                id: styleControl

                anchors.verticalCenter: parent.verticalCenter
                width: 4 * Look.styleSegmentWidth
                controlSize: Design.Small
                focusPolicy: Qt.NoFocus
                multiSelection: true
                model: [
                    { text: "B", bold: true },
                    { text: "I", italic: true },
                    { text: "U", underline: true },
                    { symbol: "qrc:/icons/strikethrough.svg" }
                ]
                Binding {
                    target: styleControl
                    property: "selection"
                    value: [panel.handler.bold ? 0 : -1, panel.handler.italic ? 1 : -1, panel.handler.underline ? 2 : -1,
                            panel.handler.strikeOut ? 3 : -1].filter(i => i >= 0)
                }
                onActivated: (index) => {
                    if (index === 0)
                        panel.handler.setBold(!panel.handler.bold);
                    else if (index === 1)
                        panel.handler.setItalic(!panel.handler.italic);
                    else if (index === 2)
                        panel.handler.setUnderline(!panel.handler.underline);
                    else
                        panel.handler.setStrikeOut(!panel.handler.strikeOut);
                }
            }

            // The text's colour: a round well, as the panel's; it opens the Colours panel.
            ColorWell {
                anchors.verticalCenter: parent.verticalCenter
                color: panel.handler.textColor.valid ? panel.handler.textColor
                     : (Tokens.dark ? Tokens.darkColors.graysWhite : Tokens.lightColors.graysBlack)
                checked: panel.host.colorsShown
                onClicked: panel.host.showColors()
            }
        }

        SearchField {
            id: search

            anchors.right: parent.right
            anchors.rightMargin: Look.fontsMargin
            anchors.verticalCenter: parent.verticalCenter
            width: Look.fontsSearchWidth
            controlSize: Design.Small
            placeholderText: "Search"
            // As macOS: Escape empties the field first, then leaves it.
            Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
        }
    }

    // ---- the families -----------------------------------------------------------------

    Rectangle {
        id: sidebar

        x: Look.fontsMargin
        y: top.height
        width: Look.fontsSidebarWidth
        height: parent.height - y - Look.fontsMargin
        radius: Look.fontsSidebarRadius
        color: Qt.tint(panel.colors.windowBackground, Qt.rgba(panel.colors.controlFill.r, panel.colors.controlFill.g,
                                                               panel.colors.controlFill.b, 0.03))
        border.width: 1
        border.color: panel.colors.labelsQuaternary

        ListView {
            id: familyList

            anchors.fill: parent
            anchors.margins: Look.fontsListInset
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: panel.families
            currentIndex: panel.families.findIndex(f => f.name === panel.family)
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            section.property: "initial"
            section.delegate: Text {
                required property string section

                width: ListView.view.width
                height: Look.fontsSectionHeight
                leftPadding: Look.fontsRowInset
                verticalAlignment: Text.AlignVCenter
                text: section
                color: panel.colors.labelsSecondary
                font.pixelSize: 11
                font.weight: Font.Bold
            }
            ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: familyRow

                required property var modelData
                required property int index
                readonly property bool chosen: modelData.name === panel.family

                width: ListView.view.width
                height: Look.fontsFamilyRowHeight

                Rectangle {
                    anchors.fill: parent
                    radius: Look.fontsRowRadius
                    visible: familyRow.chosen
                    color: panel.active ? panel.colors.accent
                         : Qt.rgba(panel.colors.controlFill.r, panel.colors.controlFill.g, panel.colors.controlFill.b, 0.1)
                }
                // "Aa" in the family, on a small white tile.
                Rectangle {
                    x: Look.fontsRowInset
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.fontsTileSize
                    height: Look.fontsTileSize
                    radius: 4
                    color: Tokens.lightColors.graysWhite
                    border.width: 1
                    border.color: Tokens.lightColors.labelsQuaternary

                    Text {
                        anchors.centerIn: parent
                        text: "Aa"
                        color: Tokens.lightColors.labelsPrimary
                        font.family: familyRow.modelData.name
                        font.pixelSize: 11
                    }
                }
                Text {
                    x: Look.fontsRowInset + Look.fontsTileSize + 8
                    width: parent.width - x - Look.fontsRowInset
                    anchors.verticalCenter: parent.verticalCenter
                    text: familyRow.modelData.name
                    elide: Text.ElideRight
                    color: familyRow.chosen && panel.active ? "white" : panel.colors.labelsPrimary
                    font.pixelSize: 13
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const before = panel.handler.typeface;
                        const styles = panel.handler.stylesOf(familyRow.modelData.name);
                        panel.family = familyRow.modelData.name;
                        // The typeface stays if the family has it; else its first (Regular).
                        panel.handler.setFamilyAndTypeface(familyRow.modelData.name,
                                                           styles.indexOf(before) >= 0 ? before : styles[0]);
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: panel.families.length === 0
            text: panel.collection === "recent" && search.text === "" ? "No Recent Fonts" : "No Fonts Found"
            color: panel.colors.labelsSecondary
            font.pixelSize: 13
        }
    }

    // ---- the typefaces ----------------------------------------------------------------

    ListView {
        id: styleList

        x: sidebar.x + sidebar.width + Look.fontsMargin
        y: top.height
        width: parent.width - x - Look.fontsMargin
        height: parent.height - y - Look.fontsMargin
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: panel.styles
        ScrollBar.vertical: ScrollBar {}

        delegate: Item {
            id: styleRow

            required property string modelData
            readonly property bool chosen: panel.family === panel.handler.fontFamily && modelData === panel.handler.typeface

            width: ListView.view.width
            height: Look.fontsStyleRowHeight

            Rectangle {
                anchors.fill: parent
                radius: Look.fontsRowRadius
                visible: styleRow.chosen
                color: Qt.rgba(panel.colors.controlFill.r, panel.colors.controlFill.g, panel.colors.controlFill.b, 0.1)
            }
            Text {
                x: Look.fontsRowInset + 6
                width: parent.width - x - Look.fontsRowInset
                anchors.verticalCenter: parent.verticalCenter
                text: styleRow.modelData
                elide: Text.ElideRight
                color: panel.colors.labelsPrimary
                font.family: panel.family
                font.styleName: styleRow.modelData
                font.pixelSize: 13
            }
            MouseArea {
                anchors.fill: parent
                onClicked: panel.handler.setFamilyAndTypeface(panel.family, styleRow.modelData)
            }
        }
    }
}

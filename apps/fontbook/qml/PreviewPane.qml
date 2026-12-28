pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFontBook

// The preview of a family or one of its typefaces, as Font Book shows it: Sample (each
// typeface's name over the alphabet and a sentence, at the slider's size), Repertoire (every
// character it has, in a grid, its code under each), Custom (text of the user's own, in
// each typeface) and Info (what the font says of itself, and where its file is).
Item {
    id: pane

    required property var host
    property var family: null
    // -1: every typeface of the family.
    property int styleIndex: -1

    readonly property var faces: family ? (styleIndex >= 0 ? [family.styles[styleIndex]] : family.styles) : []
    readonly property var face: family ? family.styles[Math.max(0, styleIndex)] : null
    readonly property var modes: ["sample", "repertoire", "custom", "info"]
    readonly property bool latin: family ? family.sample === "Aa" : true

    SegmentedControl {
        id: modeControl
        anchors.horizontalCenter: parent.horizontalCenter
        y: 12
        model: ["Sample", "Repertoire", "Custom", "Info"]
        currentIndex: pane.modes.indexOf(pane.host.previewMode)
        onActivated: index => pane.host.previewMode = pane.modes[index]
    }

    Item {
        id: body
        y: modeControl.y + modeControl.height + 12
        width: parent.width
        height: parent.height - y
        clip: true

        // ---- Sample ----------------------------------------------------------------------
        Flickable {
            anchors.fill: parent
            visible: pane.host.previewMode === "sample"
            contentHeight: samples.height + 40
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}
            Column {
                id: samples
                x: 28
                y: 10
                width: parent.width - 56
                spacing: 22
                Repeater {
                    model: pane.faces
                    Column {
                        id: sample
                        required property var modelData
                        width: samples.width
                        spacing: 6
                        Text {
                            text: sample.modelData.fullName
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: WindowMetrics.caption
                        }
                        Text {
                            width: parent.width
                            text: pane.latin ? Look.alphabet : pane.family.sample.repeat(12)
                            visible: pane.faces.length === 1
                            color: Tokens.colors.labelsPrimary
                            font.family: pane.family.family
                            font.styleName: sample.modelData.style
                            font.pixelSize: pane.host.sampleSize
                            wrapMode: Text.WrapAnywhere
                            lineHeight: 1.1
                        }
                        Text {
                            width: parent.width
                            text: pane.latin ? Look.pangram : pane.family.sample.repeat(8)
                            color: Tokens.colors.labelsPrimary
                            font.family: pane.family.family
                            font.styleName: sample.modelData.style
                            font.pixelSize: pane.host.sampleSize
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }

        // ---- Repertoire --------------------------------------------------------------------
        GridView {
            id: glyphs
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            visible: pane.host.previewMode === "repertoire"
            readonly property real cell: Math.max(44, Math.round(pane.host.sampleSize * 1.35))
            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / cell)))
            cellHeight: cell + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 400
            T.ScrollBar.vertical: ScrollBar {}
            model: visible && pane.face ? FontLibrary.repertoire(pane.face.file, pane.face.index, 20000) : []
            delegate: Item {
                id: glyph
                required property int modelData
                width: glyphs.cellWidth
                height: glyphs.cellHeight
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 0.5
                    color: "transparent"
                    border.width: 1
                    border.color: Tokens.colors.fillsOpaqueTertiary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (parent.height - 16 - height) / 2 + 2
                    text: String.fromCodePoint(glyph.modelData)
                    color: Tokens.colors.labelsPrimary
                    font.family: pane.family.family
                    font.styleName: pane.face.style
                    font.pixelSize: glyphs.cell * 0.55
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 15
                    text: glyph.modelData.toString(16).toUpperCase().padStart(4, "0")
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 9
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: pane.host.previewMode === "repertoire" && glyphs.count === 0
            text: "No Characters"
            color: Tokens.colors.labelsTertiary
            font.pixelSize: Tokens.title3Regular.pixelSize
        }

        // ---- Custom --------------------------------------------------------------------------
        Item {
            anchors.fill: parent
            visible: pane.host.previewMode === "custom"
            TextField {
                id: customField
                x: 28
                width: parent.width - 56
                text: pane.host.customText
                placeholderText: "Type text to preview"
                onTextEdited: pane.host.setCustomText(text)
            }
            Flickable {
                y: customField.height + 14
                width: parent.width
                height: parent.height - y
                contentHeight: customs.height + 30
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                T.ScrollBar.vertical: ScrollBar {}
                Column {
                    id: customs
                    x: 28
                    width: parent.width - 56
                    spacing: 16
                    Repeater {
                        model: pane.faces
                        Column {
                            id: custom
                            required property var modelData
                            width: customs.width
                            spacing: 4
                            Text {
                                text: custom.modelData.fullName
                                color: Tokens.colors.labelsSecondary
                                font.pixelSize: WindowMetrics.caption
                            }
                            Text {
                                width: parent.width
                                text: pane.host.customText
                                color: Tokens.colors.labelsPrimary
                                font.family: pane.family.family
                                font.styleName: custom.modelData.style
                                font.pixelSize: pane.host.sampleSize
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
        }

        // ---- Info ------------------------------------------------------------------------------
        Flickable {
            id: infoFlick
            anchors.fill: parent
            visible: pane.host.previewMode === "info"
            contentHeight: infoColumn.height + 40
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}
            readonly property var info: visible && pane.face ? FontLibrary.info(pane.face.file, pane.face.index) : ({})

            Column {
                id: infoColumn
                x: 28
                width: parent.width - 56
                spacing: 14

                Text {
                    width: parent.width
                    text: infoFlick.info.fullName || (pane.face ? pane.face.fullName : "")
                    color: Tokens.colors.labelsPrimary
                    font.family: pane.family ? pane.family.family : ""
                    font.styleName: pane.face ? pane.face.style : ""
                    font.pixelSize: Tokens.largeTitleRegular.pixelSize
                    elide: Text.ElideRight
                }
                Repeater {
                    model: {
                        const i = infoFlick.info;
                        if (!i || !i.location)
                            return [];
                        const size = i.size > 1048576 ? (i.size / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(i.size / 1024)) + " KB";
                        const rows = [
                            ["PostScript name", i.postScriptName], ["Full name", i.fullName], ["Family name", i.family],
                            ["Style", i.style], ["Kind", i.kind], ["Languages", (i.languages || []).join(", ")],
                            ["Version", i.version], ["Location", i.location], ["Unique name", i.uniqueName],
                            ["Manufacturer", i.manufacturer], ["Designer", i.designer], ["Copyright", i.copyright],
                            ["Trademark", i.trademark], ["Description", i.description], ["License", i.license],
                            ["Glyph count", String(i.glyphs)], ["File size", size],
                            ["Installed", i.user ? "For this user" : "For everyone on this computer (the system’s)"]
                        ];
                        return rows.filter(r => r[1] !== undefined && r[1] !== "");
                    }
                    Row {
                        id: infoRow
                        required property var modelData
                        width: infoColumn.width
                        spacing: 12
                        Text {
                            width: 120
                            horizontalAlignment: Text.AlignRight
                            text: infoRow.modelData[0]
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                        }
                        TextEdit {
                            width: infoRow.width - 132
                            text: infoRow.modelData[1]
                            color: Tokens.colors.labelsPrimary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            wrapMode: Text.Wrap
                            readOnly: true
                            selectByMouse: true
                            selectionColor: Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, 0.3)
                        }
                    }
                }
                Row {
                    spacing: 8
                    PushButton {
                        text: "Show in Files"
                        visible: pane.face !== null
                        onClicked: FontLibrary.showInFiles(pane.face.file)
                    }
                    PushButton {
                        text: "Validate Font"
                        visible: pane.family !== null
                        onClicked: pane.host.validateFamily(pane.family.family)
                    }
                    PushButton {
                        text: "Remove…"
                        visible: pane.family !== null && pane.family.anyUser
                        onClicked: pane.host.removeFamily(pane.family.family)
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: pane.family === null
        text: "No Font Selected"
        color: Tokens.colors.labelsTertiary
        font.pixelSize: 20
        font.weight: Font.DemiBold
    }
}

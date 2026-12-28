pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// Edit (Return on a photo), as WaveOS's Photos: the photo as it will be, and at the right
// on glass the tools of the tab chosen in the toolbar. Adjust has Light, Color and Black &
// White, each with its sliders and a button that puts the section back; Filters the nine,
// each shown on the photo; Crop turns and flips it, keeps a ratio, and crops it by its
// frame. The Editor draws every change at once on a smaller copy.
Item {
    id: view

    // "adjust", "filters" or "crop".
    property string mode: "adjust"
    property real topInset: Look.toolbarHeight
    // While held, the photo as it was (the M key, as in Photos).
    property bool showOriginal: false
    property var originalInfo: ({})

    readonly property var adjust: editor.adjust
    readonly property real areaWidth: width - Look.editPanelWidth - 16
    readonly property real areaHeight: height - topInset - 16

    Rectangle {
        anchors.fill: parent
        color: Tokens.colors.windowBackground
    }

    // The photo.
    Item {
        id: area
        x: 16
        y: view.topInset
        width: view.areaWidth - 16
        height: view.areaHeight

        Image {
            id: shown
            anchors.centerIn: parent
            readonly property real aspect: implicitHeight > 0 ? implicitWidth / implicitHeight : 1
            width: Math.min(parent.width, parent.height * aspect)
            height: width / aspect
            source: view.showOriginal ? (view.originalInfo.fileUrl || "")
                  : view.mode === "crop" ? editor.uncroppedUrl : editor.previewUrl
            autoTransform: true
            asynchronous: false
            cache: false
            smooth: true
            mipmap: true
            sourceSize: view.showOriginal ? Qt.size(1600, 1600) : undefined
        }
        CropFrame {
            id: cropFrame
            visible: view.mode === "crop" && !view.showOriginal
            x: shown.x
            y: shown.y
            width: shown.width
            height: shown.height
            pictureAspect: editor.turnedAspect
            ratio: panelCrop.ratio
            onCommitted: (r) => editor.setCrop(r.x, r.y, r.width, r.height)
            Connections {
                target: editor
                function onChanged() {
                    if (!cropFrame.dragging) {
                        const c = editor.crop;
                        cropFrame.crop = Qt.rect(c[0], c[1], c[2], c[3]);
                    }
                }
            }
            Component.onCompleted: {
                const c = editor.crop;
                crop = Qt.rect(c[0], c[1], c[2], c[3]);
            }
        }
    }

    // The tools, on glass at the right.
    Item {
        id: panel
        x: parent.width - width - 8
        y: view.topInset
        width: Look.editPanelWidth
        height: parent.height - view.topInset - 8

        LiquidWave {
            anchors.fill: parent
            size: LiquidWave.Medium
            radius: 18
        }

        component SectionTitle: Item {
            id: section
            property string text
            property var keys: []
            width: parent ? parent.width : 0
            height: 28
            readonly property bool changed: keys.some(k => Math.abs(view.adjust[k] || 0) > 0.005)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: section.text
                color: Tokens.colors.labelsPrimary
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Bold
            }
            // Puts the section back as it was taken.
            SymbolIcon {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: section.changed
                size: 15
                source: Look.sym("photos-recover")
                color: Tokens.colors.accent
                ActionArea {
                    label: qsTr("Reset %1").arg(section.text)
                    anchors.margins: -6
                    onClicked: editor.resetAdjust(section.keys)
                }
            }
        }
        component Adjuster: AdjustRow {
            width: parent ? parent.width : 0
            value: view.adjust[key] || 0
            onMoved: (v) => editor.setAdjust(key, v)
        }

        // Adjust.
        Flickable {
            anchors.fill: parent
            anchors.margins: 14
            visible: view.mode === "adjust"
            contentHeight: adjustColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}

            Column {
                id: adjustColumn
                width: parent.width
                spacing: 10

                SectionTitle { text: "Light"; keys: ["exposure", "brilliance", "highlights", "shadows", "brightness", "contrast", "blackPoint"] }
                Adjuster { label: "Exposure"; key: "exposure" }
                Adjuster { label: "Brilliance"; key: "brilliance" }
                Adjuster { label: "Highlights"; key: "highlights" }
                Adjuster { label: "Shadows"; key: "shadows" }
                Adjuster { label: "Brightness"; key: "brightness" }
                Adjuster { label: "Contrast"; key: "contrast" }
                Adjuster { label: "Black Point"; key: "blackPoint" }
                Item { width: 1; height: 4 }
                SectionTitle { text: "Color"; keys: ["saturation", "vibrance", "warmth", "tint"] }
                Adjuster { label: "Saturation"; key: "saturation" }
                Adjuster { label: "Vibrance"; key: "vibrance" }
                Adjuster { label: "Warmth"; key: "warmth" }
                Adjuster { label: "Tint"; key: "tint" }
                Item { width: 1; height: 4 }
                SectionTitle { text: "Black & White"; keys: ["mono", "monoTone"] }
                Adjuster { label: "Intensity"; key: "mono"; from: 0 }
                Adjuster { label: "Tone"; key: "monoTone" }
            }
        }

        // Filters: each on the photo, the one chosen ringed.
        ListView {
            anchors.fill: parent
            anchors.margins: 14
            visible: view.mode === "filters"
            clip: true
            spacing: 10
            model: editor.filters
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                id: filterRow
                required property string modelData
                width: ListView.view.width
                height: 74
                readonly property bool chosen: editor.filter === modelData
                Rectangle {
                    id: sample
                    width: 96
                    height: 66
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 8
                    color: "transparent"
                    border.width: filterRow.chosen ? 3 : 0
                    border.color: Tokens.colors.accent
                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        // Again whenever the adjustments or the turn change.
                        source: editor.path !== "" && editor.adjust !== undefined && editor.rotation >= 0
                                ? editor.filterUrl(filterRow.modelData) : ""
                    }
                }
                Text {
                    anchors.left: sample.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: editor.filterName(filterRow.modelData)
                    color: filterRow.chosen ? Tokens.colors.accentLabel : Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                    font.weight: filterRow.chosen ? Font.DemiBold : Font.Normal
                }
                ActionArea {
                    label: editor.filterName(filterRow.modelData)
                    onClicked: editor.setFilter(filterRow.modelData)
                }
            }
        }

        // Crop: turn, flip, a ratio, and Reset.
        Column {
            id: panelCrop
            anchors.fill: parent
            anchors.margins: 14
            visible: view.mode === "crop"
            spacing: 12

            // The ratio chosen (width over height, in pixels), 0 for Freeform.
            property real ratio: 0
            property string aspectName: "Freeform"
            property bool portrait: false

            function choose(name) {
                aspectName = name;
                const r = { "Freeform": 0, "Original": -1, "Square": 1, "16:9": 16 / 9, "4:3": 4 / 3, "3:2": 3 / 2, "5:4": 5 / 4, "7:5": 7 / 5 }[name];
                if (r === -1) {
                    const info = view.originalInfo;
                    ratio = editor.rotation % 180 === 0 ? (info.width || 1) / (info.height || 1) : (info.height || 1) / (info.width || 1);
                } else
                    ratio = r > 0 && portrait && r !== 1 ? 1 / r : r;
                Qt.callLater(cropFrame.applyRatio);
            }

            Row {
                spacing: 8
                PushButton {
                    text: "Rotate"
                    icon.source: Look.sym("photos-rotate-left")
                    onClicked: editor.rotate(-90)
                }
                PushButton {
                    text: "Flip"
                    icon.source: Look.sym("photos-flip")
                    onClicked: editor.flip()
                }
            }
            Text {
                text: "Aspect"
                color: Tokens.colors.labelsSecondary
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.Bold
            }
            Column {
                width: parent.width
                Repeater {
                    model: ["Freeform", "Original", "Square", "16:9", "4:3", "3:2", "5:4", "7:5"]
                    SidebarItem {
                        required property string modelData
                        width: parent.width
                        controlSize: Design.Small
                        text: modelData
                        highlighted: panelCrop.aspectName === modelData
                        icon.source: highlighted ? Look.sym("check") : ""
                        onClicked: panelCrop.choose(modelData)
                    }
                }
            }
            SegmentedControl {
                model: ["Landscape", "Portrait"]
                currentIndex: panelCrop.portrait ? 1 : 0
                enabled: panelCrop.ratio > 0 && panelCrop.ratio !== 1 && panelCrop.aspectName !== "Original"
                onActivated: (index) => {
                    panelCrop.portrait = index === 1;
                    panelCrop.choose(panelCrop.aspectName);
                }
            }
            PushButton {
                text: "Reset"
                enabled: editor.rotation !== 0 || editor.flipped || editor.crop[2] < 1 || editor.crop[3] < 1
                onClicked: {
                    panelCrop.aspectName = "Freeform";
                    panelCrop.ratio = 0;
                    editor.resetCrop();
                }
            }
        }
    }
}

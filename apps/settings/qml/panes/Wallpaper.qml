import QtQuick
import QtQuick.Dialogs
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// The desktop picture. At the top, the one showing and what goes with it; below, what
// there is to choose from: the wallpapers that follow the appearance, and the photos and
// videos the account added. A video is still on the desktop and plays on the lock screen
// and in the screen saver.
Pane {
    id: pane
    title: "Wallpaper"

    readonly property var current: wallpapers.current
    // When the screen saver starts, in minutes without input.
    readonly property var screenSaverChoices: [
        { name: "Never", value: 0 },
        { name: "After 1 minute", value: 1 },
        { name: "After 2 minutes", value: 2 },
        { name: "After 5 minutes", value: 5 },
        { name: "After 10 minutes", value: 10 },
        { name: "After 20 minutes", value: 20 },
        { name: "After 30 minutes", value: 30 },
    ]

    // The one showing, large, and beside it its name and what applies to it.
    Row {
        // It reaches a little past the margins of what is under it, and starts lower than
        // other panes' first box.
        x: -Look.wallpaperTopOutset
        width: parent.width + 2 * Look.wallpaperTopOutset
        topPadding: Look.wallpaperTopSpace
        // 10 from the picture to its box.
        spacing: 10

        WallpaperTile {
            id: preview
            wallpaper: pane.current
            bothAppearances: false
            tileWidth: Look.wallpaperPreviewWidth
            tileHeight: Look.wallpaperPreviewHeight
            // Only shows; choosing is done below.
            enabled: false
        }

        Column {
            width: parent.width - x
            spacing: 10

            Group {
                Setting {
                    title: pane.current.name ?? ""
                }
                Setting {
                    title: "Show on all Spaces"
                    Switch {
                        controlSize: Look.switchSize
                        checked: wallpapers.allSpaces
                        onToggled: wallpapers.allSpaces = checked
                    }
                }
            }
            // Screen Saver… under the box, at the right. The lock screen's clock has one look
            // here, so there is no appearance control beside it.
            PushButton {
                anchors.right: parent.right
                text: "Screen Saver…"
                onClicked: screenSaver.open()
            }
        }
    }

    // Screen Saver…: when it starts.
    Sheet {
        id: screenSaver

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Start Screen Saver when inactive"
                    Picker {
                        choices: pane.screenSaverChoices
                        value: wallpapers.screenSaverMinutes
                        onChosen: value => wallpapers.screenSaverMinutes = value
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: screenSaver.close()
            }
        }
    }

    // The line under the top, across the whole pane, parting what is showing from what
    // there is to choose.
    Item {
        width: parent.width
        height: Look.wallpaperRuleGap

        Rectangle {
            x: -pane.form.contentPadding[3]
            y: parent.height - height
            width: pane.width
            height: 1
            color: Tokens.dark ? Look.wallpaperRuleDark : Look.wallpaperRuleLight
        }
    }

    // A list of wallpapers under its name, in 13-point semibold over its first picture. It
    // is one line that scrolls sideways, running on to the window's edge;
    // a list longer than that line has Show All at the right, which lays it out in lines of
    // four, and then Show Less.
    component Section: Column {
        id: section
        property string title: ""
        property bool showAll: false
        property bool first: false
        default property alias tiles: flow.data
        readonly property int tileCount: flow.children.filter(c => c.visible !== false && c.width > 0).length

        width: parent ? parent.width : 0
        topPadding: first ? Look.wallpaperFirstListSpace : Look.wallpaperListSpace
        spacing: Look.wallpaperListGap

        Item {
            width: parent.width
            height: heading.implicitHeight

            Text {
                id: heading
                text: section.title
                color: Tokens.colors.labelsPrimary
                font.pixelSize: WindowMetrics.body
                font.weight: Font.DemiBold
            }
            Text {
                anchors.right: parent.right
                anchors.baseline: heading.baseline
                visible: section.tileCount > 4
                text: section.showAll ? "Show Less" : "Show All (" + section.tileCount + ")"
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.calloutRegular.pixelSize
                TapHandler {
                    onTapped: section.showAll = !section.showAll
                }
            }
        }
        // Four to the width, and a line of them every 109 (the picture, its name, and the
        // gap under it).
        Item {
            width: parent.width
            height: flow.implicitHeight

            // A little room round the pictures inside the clip, for the line round the one
            // showing.
            Flickable {
                id: strip
                readonly property int room: 4
                x: -room
                y: -room
                width: parent.width + room + (section.showAll ? room : pane.form.contentPadding[1])
                height: parent.height + 2 * room
                contentWidth: flow.implicitWidth + 2 * room
                contentHeight: height
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: !section.showAll
                onInteractiveChanged: contentX = 0

                Grid {
                    id: flow
                    x: strip.room
                    y: strip.room
                    columns: section.showAll ? 4 : Math.max(1, section.tileCount)
                    columnSpacing: Look.wallpaperTileSpacing
                    rowSpacing: 20
                }
            }
        }
    }

    Section {
        title: "Dynamic Wallpapers"
        first: true

        Repeater {
            model: wallpapers.dynamic

            WallpaperTile {
                required property var modelData
                wallpaper: modelData
                showName: true
                chosen: wallpapers.same(modelData, pane.current)
                onPicked: wallpapers.choose(modelData)
            }
        }
    }

    Section {
        title: "Your Photos"

        WallpaperTile {
            addCaption: "Add Photo…"
            onPicked: photoDialog.open()
        }
        Repeater {
            model: wallpapers.photos

            WallpaperTile {
                required property var modelData
                wallpaper: modelData
                showName: true
                removable: modelData.removable === true
                chosen: wallpapers.same(modelData, pane.current)
                onPicked: wallpapers.choose(modelData)
                onRemoved: wallpapers.remove(modelData)
            }
        }
    }

    Section {
        title: "Your Videos"

        WallpaperTile {
            addCaption: "Add Video…"
            onPicked: videoDialog.open()
        }
        Repeater {
            model: wallpapers.videos

            WallpaperTile {
                required property var modelData
                wallpaper: modelData
                showName: true
                removable: modelData.removable === true
                chosen: wallpapers.same(modelData, pane.current)
                onPicked: wallpapers.choose(modelData)
                onRemoved: wallpapers.remove(modelData)
            }
        }
    }

    FileDialog {
        id: photoDialog
        title: "Add Photo"
        nameFilters: ["Pictures (*.jpg *.jpeg *.png *.webp *.avif *.heic)"]
        onAccepted: wallpapers.addPhoto(selectedFile)
    }
    FileDialog {
        id: videoDialog
        title: "Add Video"
        nameFilters: ["Videos (*.mp4 *.mov *.m4v *.webm *.mkv)"]
        onAccepted: wallpapers.addVideo(selectedFile)
    }
}

import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSettings

// One wallpaper to choose in the Wallpaper pane: its picture with rounded corners, outlined
// in grey when it is the one showing, and optionally its name under it.
// A wallpaper with a picture for each appearance shows half of each; a video is marked.
Column {
    id: tile

    // The wallpaper, as Wallpapers describes one. Empty for the tile that adds one.
    property var wallpaper: ({})
    property bool chosen: false
    property bool showName: false
    // For the tile that adds a wallpaper: a sign and a caption in place of a picture.
    property string addCaption: ""
    // The account added it, so it can be taken away again.
    property bool removable: false
    signal picked
    signal removed

    property real tileWidth: Look.wallpaperTileWidth
    property real tileHeight: Look.wallpaperTileHeight

    // A wallpaper with a picture for each appearance shows half of each. Without this it
    // shows the one for the appearance in use, as the desktop does.
    property bool bothAppearances: true

    readonly property bool dynamic: wallpaper.kind === "dynamic" && bothAppearances

    // A path with a space is not a valid URL until the space is escaped.
    function fileSource(path) {
        return path ? encodeURI("file://" + path) : ""
    }

    spacing: Look.wallpaperNameGap

    Item {
        width: tile.tileWidth
        height: tile.tileHeight

        // What the tile shows, cut to rounded corners below.
        Item {
            id: face
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Rectangle {
                anchors.fill: parent
                color: Tokens.colors.fillsOpaqueQuaternary
            }
            Image {
                anchors.fill: parent
                visible: tile.addCaption.length === 0
                source: tile.addCaption.length > 0 ? "" : tile.fileSource(wallpapers.picture(tile.wallpaper, !tile.bothAppearances && Tokens.dark))
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            // The dark picture over the right half.
            Item {
                visible: tile.dynamic
                x: parent.width / 2
                width: parent.width / 2
                height: parent.height
                clip: true

                Image {
                    x: -parent.x
                    width: face.width
                    height: face.height
                    source: tile.dynamic ? tile.fileSource(wallpapers.picture(tile.wallpaper, true)) : ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
        }
        Rectangle {
            id: shape
            anchors.fill: parent
            radius: Look.wallpaperTileRadius
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: face
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        // The one showing is outlined in grey, a line just outside the picture, as WaveOS's
        // Wallpaper marks it (Look.wallpaperOutline; not the accent).
        Rectangle {
            anchors.fill: parent
            anchors.margins: -Look.wallpaperOutlineGap
            radius: Look.wallpaperTileRadius + Look.wallpaperOutlineGap
            color: "transparent"
            border.width: 1
            border.color: Tokens.dark ? Look.wallpaperOutlineDark : Look.wallpaperOutlineLight
            visible: tile.chosen
        }

        Column {
            visible: tile.addCaption.length > 0
            anchors.centerIn: parent
            spacing: 2

            // A picture with a plus on a disc at its corner, in grey, as WaveOS draws it.
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Look.wallpaperAddSign
                height: Look.wallpaperAddSign

                SymbolIcon {
                    anchors.fill: parent
                    source: "qrc:/symbols/photo.svg"
                    color: Tokens.colors.labelsTertiary
                }
                // The tile's own colour round the disc, so that it stands off the picture.
                Rectangle {
                    anchors.centerIn: disc
                    width: disc.width + 3
                    height: width
                    radius: width / 2
                    color: Tokens.colors.windowBackground

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Tokens.colors.fillsOpaqueQuaternary
                    }
                }
                Rectangle {
                    id: disc
                    x: parent.width - width + 1
                    y: parent.height - height - 3
                    width: Look.wallpaperAddBadge
                    height: width
                    radius: width / 2
                    color: Tokens.colors.labelsTertiary

                    SymbolIcon {
                        anchors.centerIn: parent
                        size: 11
                        source: "qrc:/symbols/plus.svg"
                        color: Tokens.colors.windowBackground
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.addCaption
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.subheadlineRegular.pixelSize
            }
        }

        // One that follows the appearance: WaveOS's half-filled circle, at the lower left.
        SymbolIcon {
            visible: tile.dynamic
            x: Look.wallpaperSignInset
            y: parent.height - height - Look.wallpaperSignInset
            size: Look.wallpaperSign
            source: "qrc:/symbols/appearance.svg"
            color: Tokens.colors.labelsWhite
        }

        // A video: the sign of something that plays, at the lower left.
        Rectangle {
            visible: tile.wallpaper.kind === "video"
            x: 6
            y: parent.height - height - 6
            width: 18
            height: 13
            radius: 3
            color: Tokens.colors.materialThick

            Text {
                anchors.centerIn: parent
                text: "▶"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 7
            }
        }

        HoverHandler {
            id: pointer
        }
        TapHandler {
            onTapped: tile.picked()
        }

        // Takes it out of the library; shown under the pointer.
        Rectangle {
            visible: tile.removable && pointer.hovered
            x: parent.width - width - 5
            y: 5
            width: 18
            height: 18
            radius: 9
            color: Tokens.colors.labelsSecondary

            Text {
                anchors.centerIn: parent
                text: "✕"
                color: Tokens.colors.windowBackground
                font.pixelSize: 9
            }
            TapHandler {
                onTapped: tile.removed()
            }
        }
    }

    Text {
        visible: tile.showName
        width: tile.tileWidth
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: tile.wallpaper.name ?? ""
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Tokens.subheadlineRegular.pixelSize
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPhotos

// Info (⌃I), as WaveOS's Photos shows it beside a photo, on glass: a caption to add, the
// heart, the day and time and the file's name; the camera, its lens and the exposure; the
// picture's size; and where it was taken, when its Exif says (with a link to the place on
// OpenStreetMap).
Item {
    id: panel

    property var info: ({})
    signal favouriteToggled()
    signal captionEdited(string text)

    width: Look.infoWidth
    implicitHeight: body.implicitHeight + 28

    function coordinate(value, positive, negative) {
        return Math.abs(value).toFixed(5) + "° " + (value >= 0 ? positive : negative);
    }
    function exposureText(s) {
        if (!s)
            return "";
        return s >= 1 ? s.toFixed(s >= 10 ? 0 : 1) + " s" : "1/" + Math.round(1 / s) + " s";
    }
    readonly property string shotText: {
        const parts = [];
        if (info.iso > 0) parts.push("ISO " + info.iso);
        if (info.focal > 0) parts.push(Math.round(info.focal) + " mm");
        if (info.fNumber > 0) parts.push("ƒ" + Number(info.fNumber).toFixed(1).replace(/\.0$/, ""));
        if (info.exposure > 0) parts.push(exposureText(info.exposure));
        return parts.join("   ");
    }

    // Over pictures the glass alone is too clear to read on: the panel's own fill is under it.
    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Qt.rgba(Tokens.colors.windowBackground.r, Tokens.colors.windowBackground.g, Tokens.colors.windowBackground.b, 0.82)
    }
    LiquidWave {
        anchors.fill: parent
        size: LiquidWave.Medium
        radius: 18
    }

    Column {
        id: body
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 12

        TextField {
            id: caption
            width: parent.width
            placeholderText: "Add a Caption"
            text: panel.info.caption || ""
            onEditingFinished: if (text !== (panel.info.caption || "")) panel.captionEdited(text)
        }

        Item {
            width: parent.width
            height: dayColumn.implicitHeight
            Column {
                id: dayColumn
                width: parent.width - 30
                Text {
                    width: parent.width
                    text: panel.info.dayText || ""
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    text: (panel.info.timeText || "") + (panel.info.name ? "   " + panel.info.name : "")
                    elide: Text.ElideMiddle
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                }
            }
            SymbolIcon {
                anchors.right: parent.right
                anchors.top: parent.top
                size: 18
                source: Look.sym(panel.info.favourite ? "photos-heart-fill" : "photos-heart")
                color: Tokens.colors.labelsPrimary
                ActionArea {
                    label: panel.info.favourite ? qsTr("Remove from favourites") : qsTr("Add to favourites")
                    anchors.margins: -6
                    onClicked: panel.favouriteToggled()
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Tokens.colors.labelsQuinary }

        // The camera, and the exposure in a row under it.
        Column {
            width: parent.width
            spacing: 4
            visible: (panel.info.camera || "") !== "" || panel.shotText !== ""
            Row {
                spacing: 8
                SymbolIcon {
                    size: 16
                    source: Look.sym("photos-camera")
                    color: Tokens.colors.labelsSecondary
                }
                Text {
                    width: body.width - 24
                    text: panel.info.camera || "Unknown Camera"
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                    font.weight: Font.DemiBold
                }
            }
            Text {
                visible: text !== ""
                width: parent.width
                text: panel.info.lens || ""
                elide: Text.ElideRight
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.calloutRegular.pixelSize
            }
            Text {
                visible: text !== ""
                width: parent.width
                text: panel.shotText
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.calloutRegular.pixelSize
            }
        }

        // What the file is.
        Text {
            width: parent.width
            text: (panel.info.width || "?") + " × " + (panel.info.height || "?") + "   " + (panel.info.sizeText || "") + "   " + (panel.info.format || "")
                  + (panel.info.video && panel.info.duration > 0 ? "   " + Look.duration(panel.info.duration) : "")
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }
        Text {
            visible: panel.info.edited === true
            text: "Edited"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
            font.italic: true
        }

        // Where it was taken.
        Column {
            width: parent.width
            spacing: 4
            visible: panel.info.hasLocation === true
            Row {
                spacing: 8
                SymbolIcon {
                    size: 16
                    source: Look.sym("photos-pin")
                    color: Tokens.colors.labelsSecondary
                }
                Text {
                    text: panel.info.hasLocation ? panel.coordinate(panel.info.latitude, "N", "S") + ", " + panel.coordinate(panel.info.longitude, "E", "W") : ""
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                }
            }
            Text {
                text: "Show on Map"
                color: Tokens.colors.accentLabel
                font.pixelSize: Tokens.calloutRegular.pixelSize
                ActionArea {
                    label: qsTr("Show on map")
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: Qt.openUrlExternally("https://www.openstreetmap.org/?mlat=" + panel.info.latitude + "&mlon=" + panel.info.longitude + "#map=15/"
                                                    + panel.info.latitude + "/" + panel.info.longitude)
                }
            }
        }
    }
}

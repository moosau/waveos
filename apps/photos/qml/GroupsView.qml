pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// Library's Years and Months: a card for each year or month, its photos' key picture filling
// it (a favourite where there is one) and its name and how many it holds over the top, as
// Photos' cards. A year's card opens Months at that year; a month's opens All Photos there.
GridView {
    id: view

    required property PhotoModel photos
    // "years" or "months".
    property string level: "months"
    property real topInset: Look.gridTop
    property var groups: []

    signal picked(var group)

    function refresh() {
        groups = photos.groups(level);
    }
    function scrollToYear(year) {
        for (let i = 0; i < groups.length; ++i)
            if (groups[i].year === year) {
                positionViewAtIndex(i, GridView.Beginning);
                return;
            }
    }

    Connections {
        target: view.photos
        function onCountChanged() { view.refresh(); }
        function onModelReset() { view.refresh(); }
    }
    onLevelChanged: {
        refresh();
        Qt.callLater(positionViewAtEnd);
    }
    Component.onCompleted: {
        refresh();
        positionViewAtEnd();
    }

    readonly property int columns: Math.max(1, Math.floor((width - leftMargin - rightMargin + Look.cardGap)
        / ((level === "years" ? Look.yearCardWidth : Look.monthCardWidth) + Look.cardGap)))

    model: groups
    leftMargin: 16
    rightMargin: 22
    topMargin: topInset
    bottomMargin: 20
    cellWidth: Math.floor((width - leftMargin - rightMargin) / columns)
    cellHeight: Math.round((cellWidth - Look.cardGap) * (level === "years" ? 0.62 : 0.75)) + Look.cardGap
    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: cellHeight * 2
    T.ScrollBar.vertical: ScrollBar {}

    delegate: Item {
        id: card
        required property var modelData
        required property int index
        width: view.cellWidth
        height: view.cellHeight

        Rectangle {
            id: face
            x: Look.cardGap / 2
            y: Look.cardGap / 2
            width: parent.width - Look.cardGap
            height: parent.height - Look.cardGap
            radius: Look.cardRadius
            color: Tokens.colors.fillsOpaqueQuaternary

            // The key pictures: one across the card, or for a month with several, one large
            // and two small beside it, as Photos' month cards lay them.
            Item {
                id: mosaic
                anchors.fill: parent
                readonly property var thumbs: card.modelData.thumbs
                readonly property bool split: view.level === "months" && thumbs.length >= 3 && width > 260
                visible: false
                layer.enabled: true

                Image {
                    width: mosaic.split ? parent.width * 0.66 - 1 : parent.width
                    height: parent.height
                    source: mosaic.thumbs.length > 0 ? mosaic.thumbs[0] : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(768, 768)
                }
                Image {
                    visible: mosaic.split
                    x: parent.width * 0.66 + 1
                    width: parent.width * 0.34 - 1
                    height: parent.height / 2 - 1
                    source: mosaic.split ? mosaic.thumbs[1] : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(256, 256)
                }
                Image {
                    visible: mosaic.split
                    x: parent.width * 0.66 + 1
                    y: parent.height / 2 + 1
                    width: parent.width * 0.34 - 1
                    height: parent.height / 2 - 1
                    source: mosaic.split ? mosaic.thumbs[2] : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(256, 256)
                }
            }
            Rectangle {
                id: roundMask
                anchors.fill: parent
                radius: Look.cardRadius
                visible: false
                layer.enabled: true
            }
            // The pictures, their corners rounded.
            MultiEffect {
                anchors.fill: parent
                source: mosaic
                maskEnabled: true
                maskSource: roundMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
            // The shade under the title, at the card's top.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(parent.height * 0.5, 110)
                radius: Look.cardRadius
                gradient: Gradient {
                    GradientStop { position: 0; color: "#73000000" }
                    GradientStop { position: 1; color: "#00000000" }
                }
            }
            Column {
                x: 18
                y: 14
                width: parent.width - 36
                Text {
                    width: parent.width
                    text: card.modelData.title
                    elide: Text.ElideRight
                    color: "white"
                    font.pixelSize: view.level === "years" ? Look.cardTitleSize + 6 : Look.cardTitleSize
                    font.weight: Font.Bold
                    font.family: Tokens.displayFamily
                }
                Text {
                    width: parent.width
                    text: card.modelData.subtitle
                    elide: Text.ElideRight
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.pixelSize: Look.cardSubtitleSize
                    font.weight: Font.DemiBold
                }
            }

            scale: press.pressed ? 0.985 : 1
            Behavior on scale { NumberAnimation { duration: Motion.instant } }
            ActionArea {
                label: card.modelData.title
                id: press
                onClicked: view.picked(card.modelData)
            }
        }
    }
}

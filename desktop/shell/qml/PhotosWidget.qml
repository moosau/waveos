import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

// The Photos widget, as the design's Featured Photo: one picture filling the widget, a
// different one each day, from the pictures in ~/Pictures. With none there it says where to put them. In front of a window the picture
// goes pale and grey with the other widgets.
Item {
    id: photos

    property date now: new Date()
    property string size: "small"
    property bool dimmed: false
    property bool landscape: false

    // Today's picture: the same all day, the next one tomorrow.
    readonly property int day: Math.floor((now.getTime() - now.getTimezoneOffset() * 60000) / 86400000)
    readonly property string picture: landscape ? "file:///usr/share/waveos/wallpapers/Wave/dark.jpg"
        : WidgetData.photos.length ? WidgetData.photos[day % WidgetData.photos.length] : ""
    // A new day: the folder is looked at again, for pictures put there since.
    onDayChanged: if (!landscape) WidgetData.refresh()

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    // The picture's corners are the widget's, cut to its shape.
    D.SquircleRect {
        id: shape
        anchors.fill: parent
        radius: WidgetMetrics.widgetRadius
        color: "white"
        visible: false
        layer.enabled: true
    }
    Item {
        anchors.fill: parent
        visible: image.status === Image.Ready
        opacity: photos.dimmed ? 0.55 : 1
        Behavior on opacity {
            NumberAnimation {
                duration: D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            saturation: photos.dimmed ? -1 : 0
            brightness: photos.dimmed ? 0.25 : 0
        }

        Image {
            id: image
            anchors.fill: parent
            source: photos.picture
            sourceSize: Qt.size(photos.width * 2, photos.height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 32
        visible: photos.picture === "" || image.status === Image.Error
        spacing: 4

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "No Photos"
            color: photos.dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
            font: WidgetMetrics.widgetBodyFont
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "Pictures in your Pictures folder show here."
            color: photos.dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.7)
            font: WidgetMetrics.widgetSmallFont
        }
    }
}

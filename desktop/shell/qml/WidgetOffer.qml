pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as D
import WaveOSShell
import "WidgetCatalog.js" as Catalog

Item {
    required property var gallery
    required property string kind
    required property string size
    property bool showLabel: true
    id: offer
    readonly property real pictureHeight: WidgetMetrics.widgetHeight(offer.size) * offer.gallery.previewScale

    width: WidgetMetrics.widgetWidth(offer.size) * offer.gallery.previewScale
    height: pictureHeight + WidgetMetrics.gallerySizeTop + 14

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: Catalog.kindOf(kind).name + ", " + Catalog.sizeName(size)
    Accessible.onPressAction: gallery.picked(kind, size)
    Keys.onReturnPressed: gallery.picked(kind, size)
    Keys.onSpacePressed: gallery.picked(kind, size)
    Rectangle {
        anchors.fill: pick
        radius: WidgetMetrics.widgetRadius * offer.gallery.previewScale
        color: "transparent"
        visible: offer.activeFocus
        border.width: 2
        border.color: offer.gallery.colors.controlsTint
        z: 1
    }
    WidgetFace {
        kind: offer.kind
        size: offer.size
        now: gallery.now
        maskInput: false
        blurred: false
        shadow: false
        scale: offer.gallery.previewScale * (pick.pressed ? 0.96 : 1)
        transformOrigin: Item.TopLeft
        Behavior on scale {
            NumberAnimation {
                duration: pick.pressed ? D.Motion.instant : D.Motion.control
                easing.type: D.Motion.outCubic
            }
        }
    }
    // A plus over the picture under the pointer.
    Rectangle {
        visible: pickHover.hovered
        x: -6
        y: -6
        width: WidgetMetrics.widgetBadge
        height: width
        radius: width / 2
        color: WidgetMetrics.galleryAdd
        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "#ffffff" }
        Rectangle { anchors.centerIn: parent; width: 2; height: 10; radius: 1; color: "#ffffff" }
    }
    Text {
        visible: offer.showLabel
        y: offer.pictureHeight + WidgetMetrics.gallerySizeTop
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: Catalog.sizeName(offer.size)
        color: gallery.colors.labelsSecondary
        font: WidgetMetrics.widgetSmallFont
    }
    HoverHandler {
        id: pickHover
        cursorShape: pick.moving ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    }
    // Clicked, it is added; dragged, it is taken out of the
    // gallery to where it is let go.
    MouseArea {
        id: pick
        property point start
        property bool moving: false
        width: parent.width
        height: offer.pictureHeight
        preventStealing: true
        onPressed: mouse => {
            start = Qt.point(mouse.x, mouse.y);
            moving = false;
        }
        onPositionChanged: mouse => {
            const point = mapToItem(null, mouse.x, mouse.y);
            if (!moving && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 4) {
                moving = true;
                // Where in the widget it is held, at its full size.
                gallery.dragBegan(offer.kind, offer.size, point,
                                  Qt.point(start.x / offer.gallery.previewScale, start.y / offer.gallery.previewScale));
            }
            if (moving) {
                gallery.dragMoved(point);
            }
        }
        onReleased: mouse => {
            if (moving) {
                gallery.dragEnded(mapToItem(null, mouse.x, mouse.y));
            } else {
                gallery.picked(offer.kind, offer.size);
            }
            moving = false;
        }
        onCanceled: {
            if (moving) {
                gallery.dragEnded(Qt.point(-1, -1));
            }
            moving = false;
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSTextEdit

// The ruler over the text, as TextEdit's: inches from the text's left edge, a mark every
// eighth of one (longer at the quarters, halves and inches) hanging from a line across the
// ruler, each inch numbered to the right of its mark; and, standing on the line, the
// paragraph's indents, which can be dragged: the left indent (the triangle), the first
// line's (the bar over it) and the right (the triangle at the end); and its tab stops, each
// a left tab's triangle: a click puts one there, and one is dragged along, or off the ruler
// to take it away.
Rectangle {
    id: ruler

    required property DocumentHandler handler
    // Where the text's left edge is in the ruler, and how wide the text runs.
    property real origin: Look.textInset
    property real textWidth: width - 2 * Look.textInset
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property color markColor: colors.labelsTertiary
    readonly property color markerColor: Qt.rgba(colors.controlFill.r, colors.controlFill.g, colors.controlFill.b, Look.rulerMarkerInk)
    readonly property real eighth: Look.inch / 8

    // The indents shown: the paragraph's, or where a marker is being dragged to.
    property real leftIndent: dragging === "left" || dragging === "both" ? dragLeft : handler.leftIndent
    property real firstIndent: dragging === "first" || dragging === "both" ? dragFirst : handler.firstLineIndent
    property real rightIndent: dragging === "right" ? dragRight : handler.rightIndent
    property string dragging: ""
    property real dragLeft: 0
    property real dragFirst: 0
    property real dragRight: 0
    // The tab stops shown: the paragraph's, or as they are while one is dragged (-1 for one
    // being taken away).
    property var dragTabs: []
    property int dragTab: -1
    readonly property var tabs: dragging === "tab" ? dragTabs : handler.tabStops

    color: colors.windowBackground
    implicitHeight: Look.rulerHeight

    // The marks.
    Repeater {
        model: Math.max(0, Math.floor(ruler.textWidth / ruler.eighth) + 1)

        Rectangle {
            required property int index

            readonly property real length: index % 8 === 0 ? Look.rulerTickInch
                                         : index % 4 === 0 ? Look.rulerTickHalf
                                         : index % 2 === 0 ? Look.rulerTickQuarter
                                         : Look.rulerTickEighth
            x: Math.round(ruler.origin + index * ruler.eighth)
            y: Look.rulerLine + 1
            width: 1
            height: length
            color: ruler.markColor
        }
    }

    // The inches' numbers.
    Repeater {
        model: Math.max(0, Math.floor(ruler.textWidth / Look.inch) + 1)

        Text {
            required property int index

            x: Math.round(ruler.origin + index * Look.inch) + Look.rulerNumberX
            y: Look.rulerNumberBaseline - baselineOffset
            text: index
            color: ruler.colors.labelsPrimary
            font.pixelSize: Look.rulerNumberSize
        }
    }

    // The line the marks hang from and the markers stand on.
    Rectangle {
        y: Look.rulerLine
        width: parent.width
        height: 1
        color: ruler.markColor
    }

    component Triangle: Shape {
        width: Look.rulerMarkerSize
        height: Look.rulerMarkerHeight
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: ruler.markerColor
            startX: 0
            startY: 0
            PathLine { x: Look.rulerMarkerSize; y: 0 }
            PathLine { x: Look.rulerMarkerSize / 2; y: Look.rulerMarkerHeight }
            PathLine { x: 0; y: 0 }
        }
    }

    // The left indent, the first line's over it, and the right indent.
    Triangle {
        id: leftMarker

        // Its point in the middle of the mark, a point wide, under it.
        x: ruler.origin + ruler.leftIndent + 0.5 - width / 2
        y: Look.rulerLine - height
    }
    Rectangle {
        id: firstMarker

        x: Math.round(ruler.origin + ruler.firstIndent + 0.5 - width / 2)
        y: Look.rulerBarTop
        width: Look.rulerMarkerSize
        height: Look.rulerBarHeight
        color: ruler.markerColor

        Rectangle {
            x: (parent.width - width) / 2
            y: parent.height
            width: 1
            height: Look.rulerLine - Look.rulerBarTop - parent.height
            color: ruler.markerColor
        }
    }
    Triangle {
        id: rightMarker

        x: ruler.origin + ruler.textWidth - ruler.rightIndent + 0.5 - width / 2
        y: Look.rulerLine - height
    }

    // The tab stops.
    Repeater {
        model: ruler.tabs

        Shape {
            id: tabMark
            required property var modelData

            visible: modelData >= 0 && modelData <= ruler.textWidth
            x: Math.round(ruler.origin + modelData)
            y: Look.rulerLine - height
            width: Look.tabMarkerWidth
            height: Look.tabMarkerHeight
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: ruler.markerColor
                startX: 0
                startY: 0
                PathLine { x: Look.tabMarkerWidth; y: Look.tabMarkerHeight / 2 }
                PathLine { x: 0; y: Look.tabMarkerHeight }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    // Dragging them.
    MouseArea {
        anchors.fill: parent
        enabled: ruler.handler.richText
        property real pressX: 0

        function near(px, x) { return Math.abs(px - x) <= Look.rulerMarkerSize / 2 + 2; }
        onPressed: (mouse) => {
            pressX = mouse.x;
            ruler.dragLeft = ruler.handler.leftIndent;
            ruler.dragFirst = ruler.handler.firstLineIndent;
            ruler.dragRight = ruler.handler.rightIndent;
            const onBar = mouse.y < leftMarker.y;
            if (near(mouse.x, ruler.origin + ruler.textWidth - ruler.handler.rightIndent))
                ruler.dragging = "right";
            else if (onBar && near(mouse.x, ruler.origin + ruler.handler.firstLineIndent))
                ruler.dragging = "first";
            else if (near(mouse.x, ruler.origin + ruler.handler.leftIndent))
                // The left indent takes the first line's with it when they are together.
                ruler.dragging = Math.abs(ruler.handler.leftIndent - ruler.handler.firstLineIndent) < 1 ? "both" : "left";
            else if (near(mouse.x, ruler.origin + ruler.handler.firstLineIndent))
                ruler.dragging = "first";
            else
                pressTab(mouse.x);
        }
        // Anywhere else: the tab stop there is taken up, or a new one put down.
        function pressTab(px) {
            const stops = ruler.handler.tabStops.slice();
            let at = -1;
            for (let i = 0; i < stops.length; ++i) {
                if (px >= ruler.origin + stops[i] - 3 && px <= ruler.origin + stops[i] + Look.tabMarkerWidth + 1)
                    at = i;
            }
            if (at < 0) {
                stops.push(Math.max(0, Math.min(ruler.textWidth, Math.round((px - ruler.origin) / ruler.eighth) * ruler.eighth)));
                at = stops.length - 1;
            }
            ruler.dragTabs = stops;
            ruler.dragTab = at;
            ruler.dragging = "tab";
        }
        onPositionChanged: (mouse) => {
            const by = mouse.x - pressX;
            if (ruler.dragging === "tab") {
                const stops = ruler.dragTabs.slice();
                // Off the ruler, up or down, it goes; back on, it comes back.
                const off = mouse.y < -8 || mouse.y > ruler.height + 8;
                stops[ruler.dragTab] = off ? -1 : Math.max(0, Math.min(ruler.textWidth, Math.round((mouse.x - ruler.origin) / ruler.eighth) * ruler.eighth));
                ruler.dragTabs = stops;
                return;
            }
            // Indents snap to eighths of an inch, as the ruler's marks.
            const snap = v => Math.max(0, Math.round(v / ruler.eighth) * ruler.eighth);
            if (ruler.dragging === "right") {
                ruler.dragRight = Math.min(ruler.textWidth - ruler.eighth, snap(ruler.handler.rightIndent - by));
            } else if (ruler.dragging === "first") {
                ruler.dragFirst = Math.min(ruler.textWidth, snap(ruler.handler.firstLineIndent + by));
            } else if (ruler.dragging === "left" || ruler.dragging === "both") {
                ruler.dragLeft = Math.min(ruler.textWidth, snap(ruler.handler.leftIndent + by));
                if (ruler.dragging === "both")
                    ruler.dragFirst = ruler.dragLeft;
            }
        }
        onReleased: {
            if (ruler.dragging === "tab") {
                // Two at one place are one.
                ruler.handler.setTabStops(ruler.dragTabs.filter((stop, i, all) => stop >= 0 && all.indexOf(stop) === i));
            } else if (ruler.dragging !== "") {
                ruler.handler.setIndents(ruler.dragLeft, ruler.dragFirst, ruler.dragRight);
            }
            ruler.dragging = "";
        }
        onCanceled: ruler.dragging = ""
    }

    // The hairline under it.
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.rgba(ruler.colors.controlFill.r, ruler.colors.controlFill.g, ruler.colors.controlFill.b, Look.rulerFootInk)
    }
}

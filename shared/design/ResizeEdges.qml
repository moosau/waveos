import QtQuick

// The edges and corners a window without a frame of the system's is resized by: laid over
// the whole of its content, last, it takes the pointer only along them.
//
//     ResizeEdges { anchors.fill: parent }
Item {
    id: frame

    // How deep the edges reach in; the corners twice as far.
    property real thickness: 6
    // Off for a window whose width is fixed, as Settings': only its top and foot move.
    property bool sides: true

    // A window across the whole screen has no edges, and its content is there.
    enabled: Window.visibility !== Window.FullScreen

    component Edge: MouseArea {
        required property int edges
        hoverEnabled: true
        cursorShape: edges === Qt.TopEdge || edges === Qt.BottomEdge ? Qt.SizeVerCursor
                   : edges === Qt.LeftEdge || edges === Qt.RightEdge ? Qt.SizeHorCursor
                   : edges === (Qt.TopEdge | Qt.LeftEdge) || edges === (Qt.BottomEdge | Qt.RightEdge) ? Qt.SizeFDiagCursor
                   : Qt.SizeBDiagCursor
        onPressed: frame.Window.window.startSystemResize(edges)
    }
    component Corner: Edge {
        visible: frame.sides
        width: frame.thickness * 2
        height: width
    }
    readonly property real corner: sides ? thickness * 2 : 0

    Edge { edges: Qt.TopEdge; x: frame.corner; width: parent.width - 2 * x; height: frame.thickness }
    Edge { edges: Qt.BottomEdge; x: frame.corner; y: parent.height - height; width: parent.width - 2 * x; height: frame.thickness }
    Edge { edges: Qt.LeftEdge; visible: frame.sides; y: frame.corner; width: frame.thickness; height: parent.height - 2 * y }
    Edge { edges: Qt.RightEdge; visible: frame.sides; x: parent.width - width; y: frame.corner; width: frame.thickness; height: parent.height - 2 * y }
    Corner { edges: Qt.TopEdge | Qt.LeftEdge }
    Corner { edges: Qt.TopEdge | Qt.RightEdge; x: parent.width - width }
    Corner { edges: Qt.BottomEdge | Qt.LeftEdge; y: parent.height - height }
    Corner { edges: Qt.BottomEdge | Qt.RightEdge; x: parent.width - width; y: parent.height - height }
}

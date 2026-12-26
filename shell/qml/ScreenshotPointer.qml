import QtQuick

// The pointer the design crosshair draws in place of the system's, its middle at (0, 0):
// WaveOS's crosshair, two black hairlines edged in white so they show on anything, or (to
// take a window) its camera, black edged in white, with a white lens.
Item {
    id: pointer

    property bool camera: false

    // The crosshair: 23 across, its lines 1 thick with 1 of white on either side.
    readonly property int reach: 11

    Item {
        visible: !pointer.camera

        // The white edges first, then the black lines over them.
        Rectangle { x: -pointer.reach - 1; y: -1.5; width: 2 * pointer.reach + 3; height: 3; color: "white"; opacity: 0.9 }
        Rectangle { x: -1.5; y: -pointer.reach - 1; width: 3; height: 2 * pointer.reach + 3; color: "white"; opacity: 0.9 }
        Rectangle { x: -pointer.reach; y: -0.5; width: 2 * pointer.reach + 1; height: 1; color: "black" }
        Rectangle { x: -0.5; y: -pointer.reach; width: 1; height: 2 * pointer.reach + 1; color: "black" }
    }

    // The camera: a body 22 by 15 with a hump for its viewfinder, and a lens.
    Item {
        visible: pointer.camera
        x: -11
        y: -9

        Rectangle {
            x: 6
            y: 0
            width: 10
            height: 6
            radius: 1.5
            color: "black"
            border.color: "white"
            border.width: 1
            antialiasing: true
        }
        Rectangle {
            x: 0
            y: 3
            width: 22
            height: 15
            radius: 3
            color: "black"
            border.color: "white"
            border.width: 1
            antialiasing: true
        }
        // Covers the line where the hump meets the body.
        Rectangle { x: 7; y: 3; width: 8; height: 2; color: "black" }
        Rectangle {
            x: 11 - width / 2
            y: 10.5 - height / 2
            width: 9
            height: 9
            radius: width / 2
            color: "transparent"
            border.color: "white"
            border.width: 1.5
            antialiasing: true
        }
        Rectangle {
            x: 17
            y: 5.5
            width: 2
            height: 2
            radius: 1
            color: "white"
        }
    }
}

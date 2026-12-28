import QtQuick
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// What a stack in the Dock opens into: a fan of its first items, curving up from its icon,
// or a grid of all of them on a panel of glass over it (Dock.qml has the stack's menu, which
// says which). A press anywhere else, or Escape, closes it.
Window {
    id: stack

    required property var dock
    // The folder's items (a FolderListModel) and its name.
    required property var items
    property string name
    // "fan", "grid", or "" while closed.
    property string view: ""
    // The icon's middle along the screen's edge.
    property real at: 0

    // As many as fan out; Open in Files is over them.
    readonly property int most: 10
    readonly property int fanned: Math.min(items.count, most)
    readonly property real base: dock.plateOffset + dock.plateThickness + 10

    signal opened(url address, bool folder)
    signal files

    // How far the fan has come out, or the grid come up.
    property real shown: 0

    function show(as, middle) {
        at = middle;
        view = as;
        shown = 0;
        visible = true;
        coming.restart();
    }
    function close() {
        if (visible) {
            coming.stop();
            going.restart();
        }
    }
    NumberAnimation {
        id: coming
        target: stack; property: "shown"; to: 1; duration: D.Motion.spatial; easing.type: D.Motion.outCubic
    }
    SequentialAnimation {
        id: going
        NumberAnimation { target: stack; property: "shown"; to: 0; duration: D.Motion.control; easing.type: D.Motion.inCubic }
        ScriptAction { script: { stack.visible = false; stack.view = ""; } }
    }

    width: Screen.width
    height: Screen.height
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint
    title: "Stack"

    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: stack.close()

        TapHandler {
            onTapped: stack.close()
        }

        // The fan: each item 50 over the last, swinging to the right as it goes up.
        Repeater {
            model: stack.view === "fan" ? stack.fanned + 1 : 0

            T.AbstractButton {
                id: leaf

                required property int index
                // The last is Open in Files.
                readonly property bool last: index === stack.fanned
                readonly property string file: last ? "" : stack.items.get(index, "fileName") ?? ""
                readonly property real up: (index + 0.6) * 50 * stack.shown
                readonly property real out: Math.pow(index * stack.shown, 2) * 0.9

                width: tag.width + 10 + 44
                height: 44
                // Its picture's middle over the Dock's icon; the name to the left of it.
                x: Math.min(stack.width - width - 8, stack.at + out - width + 22)
                y: stack.height - stack.base - up - height
                rotation: index * stack.shown * 0.9
                transformOrigin: Item.Right
                opacity: stack.shown
                onClicked: {
                    if (last) {
                        stack.files();
                    } else {
                        stack.opened(stack.items.get(index, "fileUrl"), stack.items.get(index, "fileIsDir"));
                    }
                    stack.close();
                }

                Rectangle {
                    id: tag
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(260, tagText.implicitWidth + 20)
                    height: 24
                    radius: 12
                    color: leaf.hovered ? D.Tokens.colors.accent : Qt.rgba(0, 0, 0, 0.62)
                    Text {
                        id: tagText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 240)
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        color: "white"
                        font.pixelSize: D.WindowMetrics.body
                        text: !leaf.last ? leaf.file
                            : stack.items.count > stack.most ? (stack.items.count - stack.most) + " More in Files"
                            : stack.items.count === 0 ? "No Items – Open in Files" : "Open in Files"
                    }
                }
                DockStackIcon {
                    anchors.right: parent.right
                    width: 44
                    height: 44
                    dark: stack.dock.dark
                    name: leaf.file
                    folder: leaf.last || stack.items.get(leaf.index, "fileIsDir") === true
                    address: leaf.last ? "" : stack.items.get(leaf.index, "fileUrl") ?? ""
                }
            }
        }

        // The grid.
        Item {
            id: panel

            readonly property int columns: Math.max(3, Math.min(6, Math.ceil(Math.sqrt(stack.items.count))))
            readonly property real cell: 104
            readonly property real most: stack.height - stack.base - 60
            readonly property bool atBottom: !stack.dock.vertical

            visible: stack.view === "grid"
            width: columns * cell + 24
            height: Math.min(most, Math.max(1, Math.ceil(stack.items.count / columns)) * cell + 24 + 44)
            x: stack.dock.edge === "left" ? stack.base : stack.dock.edge === "right" ? stack.width - stack.base - width
             : Math.max(12, Math.min(stack.width - width - 12, stack.at - width / 2))
            y: atBottom ? stack.height - stack.base - height : Math.max(40, Math.min(stack.height - height - 12, stack.at - height / 2))
            opacity: stack.shown
            scale: 0.9 + 0.1 * stack.shown
            transformOrigin: stack.dock.edge === "left" ? Item.Left : stack.dock.edge === "right" ? Item.Right : Item.Bottom

            Glass {
                anchors.fill: parent
                radius: 22
            }
            // A press on the glass itself does not close it.
            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
            }
            GridView {
                id: grid
                anchors.fill: parent
                anchors.margins: 12
                anchors.bottomMargin: 44
                clip: true
                cellWidth: panel.cell
                cellHeight: panel.cell
                model: panel.visible ? stack.items : null
                T.ScrollBar.vertical: D.ScrollBar {}

                delegate: T.AbstractButton {
                    id: cell
                    required property string fileName
                    required property url fileUrl
                    required property bool fileIsDir

                    width: grid.cellWidth
                    height: grid.cellHeight
                    onClicked: {
                        stack.opened(fileUrl, fileIsDir);
                        stack.close();
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 10
                        visible: cell.hovered
                        color: Qt.rgba(D.Tokens.colors.labelsPrimary.r, D.Tokens.colors.labelsPrimary.g, D.Tokens.colors.labelsPrimary.b, 0.08)
                    }
                    DockStackIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 9
                        width: 54
                        height: 54
                        dark: stack.dock.dark
                        name: cell.fileName
                        folder: cell.fileIsDir
                        address: cell.fileUrl
                    }
                    Text {
                        x: 6
                        y: 67
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: cell.fileName
                        color: D.Tokens.colors.labelsPrimary
                        font.pixelSize: D.WindowMetrics.caption
                    }
                }
            }
            D.PushButton {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                text: "Open in Files"
                windowActive: true
                onClicked: {
                    stack.files();
                    stack.close();
                }
            }
        }
    }
}

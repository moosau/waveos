pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSStickies

// One note on the desktop: a rectangle of its colour with
// square corners and a dark hairline round it. While it is the window in use it has a
// title bar of a deeper shade, with the close box at the left and the zoom and collapse
// boxes at the right; dragging the bar moves the note and a double click folds it up to the
// bar alone, its first line written in it (and opens it again). The bottom right corner,
// and the edges, resize it. Float on Top keeps it above other windows; Translucent lets
// what is behind show through. Where it is, its size and its text are kept as they change.
Window {
    id: note

    property string id_
    readonly property var data_: stickies.note(id_)
    property string colour: data_.color || "yellow"
    property bool collapsed: data_.collapsed === true
    property bool floating: data_.floating === true
    property bool translucent: data_.translucent === true
    // The height to open to again after folding up, and the size zoom goes back to.
    property int openHeight: data_.height || 260
    property rect zoomedFrom: Qt.rect(0, 0, 0, 0)
    // The first line of its text: its window's title, and what it shows folded up.
    property string firstLine: ""
    readonly property var look: Look.colors[colour] || Look.colors.yellow

    x: data_.x !== undefined ? data_.x : 90
    y: data_.y !== undefined ? data_.y : 120
    width: data_.width || 353
    height: collapsed ? Look.titleHeight + 2 : openHeight
    minimumWidth: Look.minimumWidth
    minimumHeight: collapsed ? Look.titleHeight + 2 : Look.minimumHeight
    maximumHeight: collapsed ? Look.titleHeight + 2 : 16777215
    visible: true
    title: note.firstLine || "Stickies"
    color: look.body
    opacity: translucent ? Look.translucentOpacity : 1
    flags: Qt.Window | Qt.FramelessWindowHint | (floating ? Qt.WindowStaysOnTopHint : 0)

    // Where it is and how big, kept as they change (the list is written a moment later).
    onXChanged: keep.restart()
    onYChanged: keep.restart()
    onWidthChanged: keep.restart()
    onHeightChanged: { if (!collapsed && height > Look.minimumHeight) openHeight = height; keep.restart(); }
    Timer {
        id: keep
        interval: 300
        onTriggered: stickies.update(note.id_, { x: note.x, y: note.y, width: note.width, height: note.openHeight })
    }

    function setColour(name) {
        colour = name;
        stickies.update(id_, { color: name });
    }
    function setCollapsed(on) {
        collapsed = on;
        stickies.update(id_, { collapsed: on });
    }
    function setFloating(on) {
        floating = on;
        stickies.update(id_, { floating: on });
    }
    function setTranslucent(on) {
        translucent = on;
        stickies.update(id_, { translucent: on });
    }
    function saveText() {
        stickies.update(id_, { html: sticky.html() });
    }
    // The close box: an empty note just goes; one with text asks first.
    function closeNote() {
        saveText();
        if (note.firstLine === "")
            stickies.remove(id_);
        else
            closeAlert.open();
    }
    // Zoom: big enough for all of its text, and back.
    function zoom() {
        if (zoomedFrom.width > 0) {
            width = zoomedFrom.width;
            openHeight = zoomedFrom.height;
            zoomedFrom = Qt.rect(0, 0, 0, 0);
            return;
        }
        zoomedFrom = Qt.rect(x, y, width, openHeight);
        const wanted = Math.min(Screen.desktopAvailableHeight - y - 20, Look.titleHeight + Look.textTop + editor.contentHeight + 24);
        openHeight = Math.max(Look.minimumHeight, wanted);
    }
    function newNote() {
        saveText();
        stickies.add(colour, x + 24, y + 24);
    }
    // Window ▸ Arrange By: Stickies puts every note in order (Main).
    signal arrangeRequested(string by)

    onClosing: close => {
        // Closed by the window manager (the Dock's Quit, the shell's): Stickies quits, and
        // the notes stay.
        saveText();
        close.accepted = false;
        stickies.quit();
    }

    Component.onCompleted: {
        sticky.load(data_.html || "", Look.fontSize);
        firstLine = sticky.firstLine();
        editor.cursorPosition = 0;
        flick.contentY = 0;
        requestActivate();
    }

    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: { note.saveText(); stickies.quit(); }
    }

    AppMenuBar {
        host: note
        sticky: sticky
    }

    StickyText {
        id: sticky
        document: editor.textDocument
        cursorPosition: editor.cursorPosition
        selectionStart: editor.selectionStart
        selectionEnd: editor.selectionEnd
    }
    Timer {
        id: saving
        interval: 600
        onTriggered: note.saveText()
    }

    // A soft shadow under it, as under any window.
    WindowShadow {
        window: note
        radius: 0
        blur: 14
        offset: 4
        strength: 0.22
        // The hairline round it.
        edge: Look.rim
    }

    // ---- the title bar -----------------------------------------------------------------
    Rectangle {
        id: bar
        width: parent.width
        height: Look.titleHeight
        color: note.active ? note.look.title : note.look.body

        MouseArea {
            anchors.fill: parent
            onPressed: note.startSystemMove()
            onDoubleClicked: note.setCollapsed(!note.collapsed)
        }

        // Folded up, the first line of the note is written in the bar.
        Text {
            x: 26
            width: parent.width - 66
            anchors.verticalCenter: parent.verticalCenter
            visible: note.collapsed
            text: note.firstLine
            elide: Text.ElideRight
            color: Qt.rgba(0, 0, 0, 0.75)
            font.family: "Helvetica"
            font.pixelSize: 10
        }

        // The close box: a square outline, a shade deeper than the bar.
        Rectangle {
            x: Look.closeX
            y: Look.boxTop
            width: Look.boxSize
            height: Look.boxSize
            visible: note.active
            color: closeArea.pressed ? Qt.rgba(0, 0, 0, 0.15) : "transparent"
            border.width: 1
            border.color: Look.boxInk
            MouseArea {
                id: closeArea
                anchors.fill: parent
                anchors.margins: -3
                onClicked: note.closeNote()
            }
        }
        // Zoom (a triangle in the corner of a box) and collapse (a box with a bar).
        Canvas {
            id: zoomBox
            x: parent.width - width - Look.zoomEnd
            y: Look.boxTop
            width: Look.boxSize
            height: Look.boxSize
            visible: note.active
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.strokeStyle = Look.boxInk;
                c.lineWidth = 1;
                c.beginPath();
                c.moveTo(width - 0.5, 0.5);
                c.lineTo(width - 0.5, height - 0.5);
                c.lineTo(0.5, height - 0.5);
                c.closePath();
                c.stroke();
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -3
                onClicked: note.zoom()
            }
        }
        Rectangle {
            x: parent.width - width - Look.collapseEnd
            y: Look.boxTop
            width: Look.boxSize
            height: Look.boxSize
            visible: note.active
            color: "transparent"
            border.width: 1
            border.color: Look.boxInk
            Rectangle {
                y: 3
                width: parent.width
                height: 1
                color: Look.boxInk
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -3
                onClicked: note.setCollapsed(!note.collapsed)
            }
        }
    }

    // ---- the text ----------------------------------------------------------------------
    Flickable {
        id: flick
        x: Look.textInset
        y: Look.titleHeight + Look.textTop
        width: parent.width - 2 * Look.textInset
        height: parent.height - y - 6
        visible: !note.collapsed
        clip: true
        contentWidth: width
        contentHeight: editor.contentHeight
        boundsBehavior: Flickable.StopAtBounds
        function ensureVisible(r) {
            if (contentY >= r.y)
                contentY = r.y;
            else if (contentY + height <= r.y + r.height)
                contentY = r.y + r.height - height;
        }

        TextEdit {
            id: editor
            width: flick.width
            height: Math.max(contentHeight, flick.height)
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            persistentSelection: true
            focus: true
            color: "black"
            selectionColor: Qt.rgba(0, 0, 0, 0.18)
            selectedTextColor: "black"
            font.family: "Helvetica"
            font.pixelSize: Look.fontSize
            onTextChanged: { saving.restart(); note.firstLine = sticky.firstLine(); }
            onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)
        }
    }

    // The corner that resizes it, and the edges.
    MouseArea {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 14
        height: 14
        visible: !note.collapsed
        cursorShape: Qt.SizeFDiagCursor
        onPressed: note.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
    }
    MouseArea {
        anchors.right: parent.right
        y: Look.titleHeight
        width: 4
        height: parent.height - y - 14
        cursorShape: Qt.SizeHorCursor
        onPressed: note.startSystemResize(Qt.RightEdge)
    }
    MouseArea {
        anchors.bottom: parent.bottom
        width: parent.width - 14
        height: 4
        visible: !note.collapsed
        cursorShape: Qt.SizeVerCursor
        onPressed: note.startSystemResize(Qt.BottomEdge)
    }
    MouseArea {
        x: 0
        y: Look.titleHeight
        width: 4
        height: parent.height - y
        cursorShape: Qt.SizeHorCursor
        onPressed: note.startSystemResize(Qt.LeftEdge)
    }

    // ---- closing a note with text ------------------------------------------------------
    Alert {
        id: closeAlert
        parent: note.contentItem
        popupType: T.Popup.Window
        title: "Do you want to save the contents of this note before closing it?"
        message: "If you don't, its text is lost."
        buttons: ["Save…", "Cancel", "Don't Save"]
        defaultButton: 0
        destructiveButton: 2
        onButtonClicked: index => {
            if (index === 0)
                saveDialog.open();
            else if (index === 2)
                stickies.remove(note.id_);
        }
    }
    FileDialog {
        id: saveDialog
        fileMode: FileDialog.SaveFile
        title: "Export Text"
        nameFilters: ["Plain Text (*.txt)"]
        selectedFile: StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/" + (note.firstLine.replace(/[\/\\:]/g, "-").slice(0, 60) || "Note") + ".txt"
        property bool thenRemove: true
        onAccepted: {
            if (stickies.exportText(note.id_, selectedFile.toString()) && thenRemove)
                stickies.remove(note.id_);
            thenRemove = true;
        }
    }
    function exportText() {
        saveText();
        saveDialog.thenRemove = false;
        saveDialog.open();
    }
    FileDialog {
        id: importDialog
        fileMode: FileDialog.OpenFile
        title: "Import Text"
        nameFilters: ["Text (*.txt *.md *.text)", "All Files (*)"]
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        onAccepted: stickies.importText(selectedFile.toString())
    }
    function importText() {
        importDialog.open();
    }
}

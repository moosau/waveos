import QtQuick
import "../qml" as Preview

Item {
    Preview.EditHistory { id: history }
    Component.onCompleted: {
        history.record({picture: 1});
        if (history.undo({picture: 2}).picture !== 1 || !history.canRedo || history.canUndo)
            return Qt.exit(1);
        if (history.redo({picture: 1}).picture !== 2 || history.canRedo || !history.canUndo)
            return Qt.exit(2);
        history.undo({picture: 2});
        history.record({picture: 3});
        if (history.canRedo || history.undo({picture: 4}).picture !== 3)
            return Qt.exit(3);
        history.reset();
        if (history.canRedo || history.canUndo) return Qt.exit(4);
        console.log("OK 10 passed");
        Qt.quit();
    }
}

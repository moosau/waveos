import QtQml

// The document supplies a snapshot before each change or history traversal.
QtObject {
    property var past: []
    property var future: []
    readonly property bool canUndo: past.length > 0
    readonly property bool canRedo: future.length > 0

    function reset() {
        past = [];
        future = [];
    }
    function record(state) {
        past = past.concat([state]);
        future = [];
    }
    function undo(current) {
        if (!canUndo) return current;
        const previous = past[past.length - 1];
        future = future.concat([current]);
        past = past.slice(0, -1);
        return previous;
    }
    function redo(current) {
        if (!canRedo) return current;
        const next = future[future.length - 1];
        past = past.concat([current]);
        future = future.slice(0, -1);
        return next;
    }
}

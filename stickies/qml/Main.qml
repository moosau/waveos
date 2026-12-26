pragma ComponentBehavior: Bound
import QtQuick
import WaveOSStickies

// Stickies: a window for each note (StickyNote), made as a note comes and unmade as it
// goes, the others left as they are. Started again, Stickies brings its notes forward.
QtObject {
    id: app

    // The note last in use: the one the next note is placed after.
    property var lastNote: null

    property ListModel ids: ListModel {}

    function sync() {
        const wanted = stickies.notes.map(n => n.id);
        for (let i = ids.count - 1; i >= 0; --i) {
            if (wanted.indexOf(ids.get(i).noteId) < 0)
                ids.remove(i);
        }
        for (const id of wanted) {
            let found = false;
            for (let i = 0; i < ids.count; ++i) {
                if (ids.get(i).noteId === id) {
                    found = true;
                    break;
                }
            }
            if (!found)
                ids.append({ noteId: id });
        }
    }

    // Window ▸ Arrange By: the notes in a cascade from the top left, in the order asked for.
    function arrange(by) {
        const order = stickies.arranged(by);
        for (let i = 0; i < order.length; ++i) {
            for (let j = 0; j < windows.count; ++j) {
                const w = windows.objectAt(j);
                if (w && w.id_ === order[i]) {
                    w.x = 40 + 24 * i;
                    w.y = 60 + 24 * i;
                    w.raise();
                }
            }
        }
    }

    Component.onCompleted: sync()

    property Connections changes: Connections {
        target: stickies
        function onNotesChanged() { app.sync(); }
    }

    property Instantiator windows: Instantiator {
        model: app.ids
        delegate: StickyNote {
            id: win
            required property string noteId
            id_: noteId
            onActiveChanged: if (active) app.lastNote = win
            onArrangeRequested: by => app.arrange(by)
        }
    }

    property Connections door_: Connections {
        target: door
        function onActivated() {
            for (let i = 0; i < app.windows.count; ++i) {
                const w = app.windows.objectAt(i);
                if (w) {
                    w.show();
                    w.raise();
                }
            }
            const last = app.lastNote || app.windows.objectAt(app.windows.count - 1);
            if (last)
                last.requestActivate();
        }
    }
}

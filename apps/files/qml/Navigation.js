.pragma library

// The keys every view shares. `columns` is how many items there are in a row of the
// view (1 for a list); `view` scrolls to a row with ensureVisible().
function handleKey(host, event, model, columns, view) {
    const ctrl = event.modifiers & Qt.ControlModifier;
    const shift = event.modifiers & Qt.ShiftModifier;
    const move = (delta) => {
        const n = model.count;
        if (n === 0)
            return;
        let row = model.currentRow;
        row = row < 0 ? (delta > 0 ? 0 : n - 1) : Math.max(0, Math.min(n - 1, row + delta));
        model.select(row, shift ? 2 : 0);
        view.ensureVisible(row);
    };
    switch (event.key) {
    case Qt.Key_Menu:
    case Qt.Key_F10:
        if (event.key === Qt.Key_F10 && !shift)
            return;
        const row = model.currentRow;
        const point = view.mapToItem(null, view.width / 2, view.height / 2);
        if (row >= 0 && model.isSelected(row))
            host.showItemMenu(model, row, point);
        else
            host.showBackgroundMenu(model, point);
        event.accepted = true;
        return;
    case Qt.Key_Space:
        // Quick Look; ^Y too.
        host.toggleQuickLook();
        event.accepted = true;
        return;
    case Qt.Key_Y:
        if (ctrl) {
            host.toggleQuickLook();
            event.accepted = true;
            return;
        }
        break;
    case Qt.Key_Down:
        if (ctrl)
            host.openSelection(false);
        else
            move(columns);
        event.accepted = true;
        return;
    case Qt.Key_Up:
        if (ctrl)
            host.goUp();
        else
            move(-columns);
        event.accepted = true;
        return;
    case Qt.Key_Right:
        if (columns > 1) {
            move(1);
            event.accepted = true;
        }
        return;
    case Qt.Key_Left:
        if (columns > 1) {
            move(-1);
            event.accepted = true;
        }
        return;
    case Qt.Key_Home:
        if (model.count) {
            model.select(0, shift ? 2 : 0);
            view.ensureVisible(0);
        }
        event.accepted = true;
        return;
    case Qt.Key_End:
        if (model.count) {
            model.select(model.count - 1, shift ? 2 : 0);
            view.ensureVisible(model.count - 1);
        }
        event.accepted = true;
        return;
    case Qt.Key_Return:
    case Qt.Key_Enter:
        // Return renames; ⌘O and ⌘↓ open.
        if (ctrl)
            host.openSelection(false);
        else if (model.selectionCount === 1 && !model.isVirtual && !model.isTrash)
            host.startRename();
        else
            host.openSelection(false);
        event.accepted = true;
        return;
    case Qt.Key_F2:
        host.startRename();
        event.accepted = true;
        return;
    case Qt.Key_Escape:
        if (host.searching)
            host.closeSearch();
        else
            model.clearSelection();
        event.accepted = true;
        return;
    case Qt.Key_Backspace:
        if (!ctrl && !shift) {
            host.goBack();
            event.accepted = true;
        }
        return;
    }
    // Typing a name selects the first item it starts.
    if (!ctrl && !(event.modifiers & Qt.AltModifier) && event.text.length > 0 && event.text.charCodeAt(0) >= 32) {
        const row = model.findPrefix(host.extendPrefix(event.text), 0);
        if (row >= 0) {
            model.select(row, 0);
            view.ensureVisible(row);
        }
        event.accepted = true;
    }
}

// A folder collection and the application service must never share a name.
function openSelection(model, newWindow, operations, application, navigate) {
    const documents = [], folders = [];
    for (let row = 0; row < model.count; ++row) {
        if (model.isSelected(row))
            (model.isDirAt(row) ? folders : documents).push(model.urlAt(row));
    }
    if (documents.length)
        operations.open(documents);
    if (folders.length === 1 && !newWindow)
        navigate(folders[0]);
    else
        for (const url of folders)
            application.newWindow(url, []);
}

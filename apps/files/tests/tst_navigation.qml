import QtQuick
import "../qml/Navigation.js" as Navigation

QtObject {
    Component.onCompleted: {
        let seen = -1;
        let command = "";
        const model = {count: 5, currentRow: -1, selectionCount: 1,
            select: (row, flags) => { model.currentRow = row; model.flags = flags; },
            findPrefix: text => text === "ab" ? 3 : -1};
        const view = {ensureVisible: row => seen = row};
        const host = {startRename: () => command = "rename", openSelection: () => command = "open",
                      extendPrefix: text => "a" + text};
        const press = (key, modifiers = 0, text = "") => {
            const event = {key, modifiers, text, accepted: false};
            Navigation.handleKey(host, event, model, 2, view);
            return event.accepted;
        };
        if (!press(Qt.Key_Up) || seen !== 4 || !press(Qt.Key_Up, Qt.ShiftModifier)
            || seen !== 2 || model.flags !== 2 || !press(Qt.Key_Return) || command !== "rename"
            || !press(Qt.Key_Return, Qt.ControlModifier) || command !== "open"
            || !press(Qt.Key_B, 0, "b") || seen !== 3 || press(Qt.Key_F3))
            return Qt.exit(1);
        const opened = [];
        const items = {count: 3, isSelected: i => true, isDirAt: i => i > 0, urlAt: i => "item" + i};
        const open = separate => Navigation.openSelection(items, separate,
            {open: urls => opened.push(urls.join(","))}, {newWindow: url => opened.push("new " + url)},
            url => opened.push("here " + url));
        open(false);
        items.count = 2;
        open(false);
        open(true);
        if (opened.join("|") !== "item0|new item1|new item2|item0|here item1|item0|new item1")
            return Qt.exit(2);
        view.mapToItem = () => Qt.point(0, 0);
        model.isSelected = () => true;
        host.showItemMenu = () => command = "menu";
        if (!press(Qt.Key_Menu) || command !== "menu" || press(Qt.Key_F10) || !press(Qt.Key_F10, Qt.ShiftModifier))
            return Qt.exit(3);
        console.log("OK 16 passed");
        Qt.quit();
    }
}

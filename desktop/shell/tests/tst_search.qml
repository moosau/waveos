import QtQml
import "../qml/ControlGrid.js" as GridLayout
import "../qml/SearchResults.js" as Results

QtObject {
    Component.onCompleted: {
        const rows = Results.combine([
            [["first", "second"], 1, title => ({sort: "app", title: title})],
            [["doc"], 2, title => ({sort: "file", group: "Documents", title: title})],
            [[], 0, value => value]
        ]);
        if (rows.length !== 2 || rows[0].title !== "first"
            || Results.chips(rows, ["Pictures", "Documents"]).join(",") !== "Applications,Files,Documents"
            || !Results.inCategory(rows[1], "Files") || !Results.inCategory(rows[1], "Documents")
            || Results.inCategory(rows[0], "Documents")) {
            Qt.exit(1);
            return;
        }
        const grid = GridLayout.pack(["wide", "hidden", "invalid", "small"], id => id !== "hidden",
            id => ({ w: id === "wide" ? 3 : id === "invalid" ? 5 : 1, h: 1 }));
        const actions = Results.actions(true, false, false);
        if (grid.length !== 2 || grid[1].column !== 3 || Results.groupOf({mime:"image/jpeg"}) !== "Images"
            || Results.firstLine("\n a  b") !== "a b" || Results.ago(0, 3600000) !== "1 hr ago"
            || !actions.some(a => Results.actionMatches(a, "suspend"))
            || actions.find(a => a.key === "dark").title !== "Turn Off Dark Mode") {
            Qt.exit(1);
            return;
        }
        const files = [{mime: "image/png", opener: "Preview"}, {isDir: true, opener: "Files"},
                       {mime: "application/pdf", opener: "Preview"}];
        const chips = Results.fileChips(files, name => ({name}), 1, ["Folders", "Images", "PDF"]);
        if (chips.join(",") !== "Preview,Folders,Images,PDF"
            || Results.fileEntry(files[2]).group !== "PDF"
            || Results.actionEntry(actions[0], "actions").detail !== ""
            || Results.windowEntry({appId: "foo"}, [{id:"foo.desktop", icon:"test"}]).icon !== "test"
            || Results.copyEntry({text:"first\nsecond", time:0}, 5000).title !== "first") {
            Qt.exit(2);
            return;
        }
        console.log("OK 18 passed");
        Qt.quit();
    }
}

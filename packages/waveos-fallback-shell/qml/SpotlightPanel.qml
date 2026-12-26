import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Spotlight: unified search capsule that expands with apps, settings panes,
// quick actions, files and an inline calculator.
Item {
    id: root

    width: 620
    property string query: ""
    property int selectedIndex: 0
    property var results: []
    readonly property bool expanded: query.trim().length > 0 && results.length > 0

    implicitHeight: capsule.height + (expanded ? 8 + resultsPanel.height : 0)
    height: implicitHeight

    function reset() {
        input.text = "";
        query = "";
        results = [];
        selectedIndex = 0;
    }

    function focusInput() {
        input.forceActiveFocus();
    }

    function updateResults(text) {
        query = text;
        results = computeResults(text);
        if (selectedIndex >= results.length)
            selectedIndex = 0;
    }

    function computeResults(text) {
        const t = text.trim();
        if (!t)
            return [];
        const ql = t.toLowerCase();
        const out = [];

        const calc = Shell.evaluate(t);
        if (calc && calc.valid) {
            out.push({
                kind: "calc", title: "= " + calc.value, subtitle: t + "  •  Press Enter to copy",
                value: calc.value, icon: "plus"
            });
        }

        // Installed applications (WaveOS + scanned desktop entries)
        const apps = Shell.apps || [];
        let appCount = 0;
        for (let i = 0; i < apps.length && appCount < 5; ++i) {
            const a = apps[i];
            const hay = ((a.name || "") + " " + (a.comment || "") + " " + (a.desktopId || "")).toLowerCase();
            if (hay.indexOf(ql) === -1)
                continue;
            out.push({
                kind: "app", title: a.name, subtitle: a.comment || a.desktopId || "Application",
                icon: a.icon || "application-x-executable", appId: a.id
            });
            ++appCount;
        }

        // System Settings panes
        const panes = [
            { name: "Appearance", icon: "sun", panel: "background" },
            { name: "Displays", icon: "apps", panel: "display" },
            { name: "Network", icon: "wifi", panel: "network" },
            { name: "Wi-Fi", icon: "wifi", panel: "wifi" },
            { name: "Bluetooth", icon: "bluetooth", panel: "bluetooth" },
            { name: "Sound", icon: "volume", panel: "sound" },
            { name: "Power", icon: "power", panel: "power" },
            { name: "Date & Time", icon: "restart", panel: "datetime" },
            { name: "Notifications", icon: "info", panel: "notifications" },
            { name: "About", icon: "waveos", panel: "about" }
        ];
        for (let i = 0; i < panes.length && out.length < 8; ++i) {
            if (panes[i].name.toLowerCase().indexOf(ql) !== -1) {
                out.push({
                    kind: "settings", title: panes[i].name, subtitle: "System Settings",
                    icon: panes[i].icon, panel: panes[i].panel
                });
            }
        }

        // Quick actions
        if (ql.length >= 2) {
            if ("dark mode appearance theme".indexOf(ql) !== -1)
                out.push({ kind: "action", title: "Toggle Dark Appearance", subtitle: "Quick Action", icon: "moon", action: "dark" });
            if ("overview windows".indexOf(ql) !== -1)
                out.push({ kind: "action", title: "Show Overview", subtitle: "Quick Action", icon: "apps", action: "mission" });
            if ("lock screen".indexOf(ql) !== -1)
                out.push({ kind: "action", title: "Lock Screen", subtitle: "Quick Action", icon: "lock", action: "lock" });
            if ("terminal".indexOf(ql) !== -1)
                out.push({ kind: "action", title: "Open Terminal", subtitle: "Quick Action", icon: "terminal", action: "terminal" });
        }

        // Files & folders in common locations
        const files = Shell.searchFiles(t);
        for (let i = 0; i < files.length && out.length < 9; ++i) {
            out.push({
                kind: "file", title: files[i].name, subtitle: files[i].path, path: files[i].path,
                isDir: files[i].isDir, icon: files[i].isDir ? "folder" : "doc"
            });
        }

        return out.slice(0, 9);
    }

    function activate(index) {
        const list = root.results;
        if (!list || index < 0 || index >= list.length)
            return;
        const r = list[index];
        if (r.kind === "calc") {
            Shell.copyText(r.value);
            ShellState.closePanels();
        } else if (r.kind === "app") {
            Shell.launchApp(r.appId);
            ShellState.closePanels();
        } else if (r.kind === "settings") {
            Shell.launchExec("gnome-control-center " + r.panel);
            ShellState.closePanels();
        } else if (r.kind === "file") {
            Shell.openPath(r.path);
            ShellState.closePanels();
        } else if (r.kind === "action") {
            if (r.action === "dark") {
                Shell.toggleDark();
                ShellState.closePanels();
            } else if (r.action === "mission") {
                ShellState.openPanel("missionControl");
            } else if (r.action === "lock") {
                ShellState.closePanels();
                Shell.lockScreen();
            } else if (r.action === "terminal") {
                Shell.launchApp("waveos.terminal");
                ShellState.closePanels();
            }
        }
    }

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    Column {
        width: parent.width
        spacing: 8

        // Search capsule
        Item {
            id: capsule
            width: parent.width
            height: 56

            GlassSurface {
                anchors.fill: parent
                tier: "floating"
                radius: 24
                shadowEnabled: true
            }

            Icon {
                id: searchGlyph
                x: 19
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 20
                color: KitTokens.textSecondary
            }

            Text {
                visible: input.text.length === 0
                anchors.left: searchGlyph.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Search"
                font.family: KitTokens.fontSans
                font.pixelSize: 16
                color: KitTokens.textTertiary
            }

            TextInput {
                id: input
                anchors.left: searchGlyph.right
                anchors.leftMargin: 12
                anchors.right: clearButton.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                verticalAlignment: TextInput.AlignVCenter
                font.family: KitTokens.fontSans
                font.pixelSize: 16
                color: KitTokens.textPrimary
                selectionColor: KitTokens.accentSoft
                selectedTextColor: KitTokens.textPrimary
                clip: true
                focus: true

                onTextChanged: root.updateResults(text)
                onAccepted: root.activate(root.selectedIndex)

                Keys.onDownPressed: (event) => {
                    if (root.results.length > 0)
                        root.selectedIndex = (root.selectedIndex + 1) % root.results.length;
                    event.accepted = true;
                }
                Keys.onUpPressed: (event) => {
                    if (root.results.length > 0)
                        root.selectedIndex = (root.selectedIndex - 1 + root.results.length) % root.results.length;
                    event.accepted = true;
                }
                Keys.onEscapePressed: (event) => {
                    ShellState.closePanels();
                    event.accepted = true;
                }
            }

            Item {
                id: clearButton
                visible: input.text.length > 0
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: clearMouse.containsMouse ? KitTokens.bgControlActive : KitTokens.bgControl
                }
                Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 9
                    color: KitTokens.textSecondary
                }
                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        input.text = "";
                        input.forceActiveFocus();
                    }
                }
            }
        }

        // Results card
        Item {
            id: resultsPanel
            visible: root.expanded
            width: parent.width
            height: resultsColumn.implicitHeight + 12

            GlassSurface {
                anchors.fill: parent
                tier: "floating"
                radius: 16
                shadowEnabled: true
            }

            Column {
                id: resultsColumn
                x: 6
                y: 6
                width: parent.width - 12
                spacing: 1

                Repeater {
                    model: root.results

                    delegate: Rectangle {
                        id: resultRow
                        required property var modelData
                        required property int index

                        readonly property bool selected: index === root.selectedIndex

                        width: resultsColumn.width
                        height: 46
                        radius: 11
                        color: selected
                            ? KitTokens.accentPrimary
                            : (rowMouse.containsMouse ? KitTokens.bgControlHover : "transparent")
                        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 10

                            Image {
                                visible: resultRow.modelData.kind === "app"
                                width: 28
                                height: 28
                                sourceSize.width: 56
                                sourceSize.height: 56
                                source: "image://waveos/" + (resultRow.modelData.icon || "application-x-executable")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                asynchronous: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Icon {
                                visible: resultRow.modelData.kind !== "app"
                                width: 28
                                height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                name: {
                                    if (resultRow.modelData.kind === "calc") return "plus";
                                    if (resultRow.modelData.kind === "file") return resultRow.modelData.isDir ? "folder" : "doc";
                                    return resultRow.modelData.icon || "info";
                                }
                                size: 17
                                color: resultRow.selected ? "#FFFFFF" : KitTokens.textPrimary
                            }

                            Column {
                                width: parent.width - 28 - 10 - kindBadge.width - 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Text {
                                    width: parent.width
                                    text: resultRow.modelData.title || ""
                                    elide: Text.ElideRight
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeBody
                                    font.weight: Font.DemiBold
                                    color: resultRow.selected ? "#FFFFFF" : KitTokens.textPrimary
                                }
                                Text {
                                    width: parent.width
                                    text: resultRow.modelData.subtitle || ""
                                    elide: Text.ElideRight
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeSubheadline
                                    color: resultRow.selected ? Qt.rgba(1, 1, 1, 0.82) : KitTokens.textSecondary
                                }
                            }

                            Text {
                                id: kindBadge
                                anchors.verticalCenter: parent.verticalCenter
                                text: {
                                    const k = resultRow.modelData.kind;
                                    if (k === "calc") return "Calculator";
                                    if (k === "app") return "Application";
                                    if (k === "settings") return "Settings";
                                    if (k === "action") return "Action";
                                    if (k === "file") return resultRow.modelData.isDir ? "Folder" : "File";
                                    return "";
                                }
                                font.family: KitTokens.fontSans
                                font.pixelSize: KitTokens.typeCaption
                                font.weight: Font.Medium
                                color: resultRow.selected ? Qt.rgba(1, 1, 1, 0.78) : KitTokens.textTertiary
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = resultRow.index
                            onClicked: root.activate(resultRow.index)
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Dialogs as Dialogs
import QtCore
import WaveOS.Design
import WaveOSSystemInformation

// System Information's window, measured from the design: a window of 910 by 602; a title bar 32 tall with the traffic
// lights centred 16 down, the first 16 in, and
// the computer's model as the title at 225; the sidebar's glass under it, 8 in, to 210, its
// outline of Hardware, Network and Software with their parts in 11-point, rows 15 apart, the
// chosen one on an accent pill from 18 to 200; the chosen part's report at 225, its heading
// centred 49 down, its lines from 76, 13 apart, all in 11-point, the values 143.5 past the
// names; and at the foot, under a hairline at 572.5, the path to it (the computer's name ›
// Hardware).
Window {
    id: window

    readonly property var tree: [
        { id: "hardware", title: "Hardware", children: [
            { id: "audio", title: "Audio" }, { id: "bluetooth", title: "Bluetooth" }, { id: "camera", title: "Camera" },
            { id: "discburning", title: "Disc Burning" }, { id: "ethernet", title: "Ethernet" },
            { id: "graphics", title: "Graphics/Displays" }, { id: "memory", title: "Memory" }, { id: "nvme", title: "NVMExpress" },
            { id: "pci", title: "PCI" }, { id: "power", title: "Power" }, { id: "printers", title: "Printers" },
            { id: "sata", title: "SATA" }, { id: "storage", title: "Storage" }, { id: "usb", title: "USB" } ] },
        { id: "network", title: "Network", children: [
            { id: "firewall", title: "Firewall" }, { id: "locations", title: "Locations" }, { id: "volumes", title: "Volumes" },
            { id: "wifi", title: "Wi-Fi" } ] },
        { id: "software", title: "Software", children: [
            { id: "applications", title: "Applications" }, { id: "extensions", title: "Extensions" }, { id: "fonts", title: "Fonts" },
            { id: "installations", title: "Installations" }, { id: "language", title: "Language & Region" }, { id: "logs", title: "Logs" },
            { id: "startup", title: "Startup Items" } ] },
    ]
    // The outline as rows: {id, title, group (the top level's id), top}.
    property var collapsed: ({})
    readonly property var rows: {
        const list = [];
        for (const group of tree) {
            list.push({ id: group.id, title: group.title, group: group.id, top: true });
            if (!collapsed[group.id]) {
                for (const child of group.children) {
                    list.push({ id: child.id, title: child.title, group: group.id, top: false });
                }
            }
        }
        return list;
    }
    property string selected: startCategory !== "" ? startCategory : "hardware"
    property int generation: 0
    readonly property var report: { generation; return info.category(selected); }
    readonly property var current: {
        for (const group of tree) {
            if (group.id === selected) {
                return { title: group.title, group: group.title };
            }
            for (const child of group.children) {
                if (child.id === selected) {
                    return { title: child.title, group: group.title };
                }
            }
        }
        return { title: "", group: "" };
    }
    property int chosenRow: -1
    onSelectedChanged: chosenRow = -1

    function allIds() {
        const ids = [];
        for (const group of tree) {
            ids.push(group.id + "|" + group.title);
            for (const child of group.children) {
                ids.push(child.id + "|" + child.title);
            }
        }
        return ids;
    }
    function refresh() {
        info.refresh();
        generation++;
    }
    function move(step) {
        const index = rows.findIndex(r => r.id === selected);
        const next = rows[Math.max(0, Math.min(rows.length - 1, index + step))];
        if (next) {
            selected = next.id;
        }
    }

    width: 910
    height: 602
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    title: info.modelName
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
    }
    Shortcut { sequences: [StandardKey.Close]; onActivated: window.close() }
    Shortcut { sequences: [StandardKey.Quit]; onActivated: Qt.quit() }
    Shortcut { sequences: [StandardKey.Refresh, "Ctrl+R"]; onActivated: window.refresh() }

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
            anchors.fill: parent

            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            WindowBackground {
                anchors.fill: parent
                sidebar: sidebar
            }

            // The title bar.
            Item {
                width: parent.width
                height: 32
                WindowMover {
                    anchors.fill: parent
                }
                Text {
                    x: 225
                    y: 16 - height / 2
                    text: info.modelName
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: Tokens.colors.labelsPrimary
                }
            }

            Report {
                x: 225
                y: 32
                width: parent.width - x - 12
                height: parent.height - 30 - y
                host: window
                report: window.report
            }

            // The path at the foot.
            Rectangle {
                x: 210
                y: parent.height - 30
                width: parent.width - x
                height: 1
                color: Tokens.colors.labelsQuaternary
            }
            Row {
                x: 224
                y: parent.height - 14 - height / 2
                spacing: 4.5
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/symbols/computer.svg"
                    size: 16
                    color: Tokens.colors.labelsSecondary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: info.computerName + " › " + window.current.group
                          + (window.current.title !== window.current.group ? " › " + window.current.title : "")
                    font.pixelSize: 13
                    color: Tokens.colors.labelsSecondary
                }
            }

            SidebarPanel {
                id: sidebar
                y: 24
                width: 218
                height: parent.height - y
                showsControls: false

                Flickable {
                    id: outline
                    width: parent.width
                    height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - sidebar.look.padding[2]
                    contentHeight: outlineColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    focus: true
                    T.ScrollBar.vertical: ScrollBar {}
                    Keys.onUpPressed: window.move(-1)
                    Keys.onDownPressed: window.move(1)

                    Column {
                        id: outlineColumn
                        width: parent.width
                        Repeater {
                            model: window.rows
                            T.AbstractButton {
                                id: line
                                required property var modelData
                                readonly property bool chosen: modelData.id === window.selected
                                readonly property bool active: Tokens.alwaysActive || Window.active
                                width: outlineColumn.width
                                height: 15
                                onClicked: {
                                    window.selected = modelData.id;
                                    outline.forceActiveFocus();
                                }
                                background: Rectangle {
                                    x: 10
                                    width: line.width - 20
                                    height: line.height
                                    radius: height / 2
                                    visible: line.chosen
                                    color: line.active ? Tokens.colors.accent : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.14)
                                }
                                contentItem: Item {
                                    T.AbstractButton {
                                        x: 11
                                        width: 14
                                        height: line.height
                                        visible: line.modelData.top
                                        onClicked: {
                                            const c = Object.assign({}, window.collapsed);
                                            c[line.modelData.id] = !c[line.modelData.id];
                                            window.collapsed = c;
                                        }
                                        contentItem: Glyph {
                                            kind: window.collapsed[line.modelData.id] ? "chevronRight" : "chevronDown"
                                            size: 9
                                            weight: Font.Bold
                                            color: line.chosen && line.active ? Tokens.colors.labelsWhite : Tokens.colors.labelsSecondary
                                        }
                                    }
                                    Text {
                                        x: line.modelData.top ? 27 : 43
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: line.modelData.title
                                        font.pixelSize: 11
                                        color: line.chosen && line.active ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary
                                    }
                                }
                            }
                        }
                    }
                }
            }

            WindowControls {
                x: 16 - Tokens.windowLooks.standard.padding - Tokens.windowLooks.standard.size / 2
                y: 16 - height / 2
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    Dialogs.FileDialog {
        id: saveDialog
        fileMode: Dialogs.FileDialog.SaveFile
        currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
        selectedFile: currentFolder + "/" + info.modelName + ".txt"
        nameFilters: ["Text files (*.txt)"]
        onAccepted: info.save(selectedFile, info.reportText(window.allIds()))
    }
    function save() {
        saveDialog.open();
    }
    function copyReport() {
        Clipboard.text = info.reportText([selected + "|" + current.title]);
    }

    ResizeEdges { anchors.fill: parent; thickness: 5 }
}

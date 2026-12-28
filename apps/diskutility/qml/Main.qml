pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import QtQuick.Dialogs as Dialogs
import QtCore
import WaveOS.Design
import WaveOSDiskUtility

// Disk Utility's window: the sidebar's glass at the left with the disks
// under Internal, External and Disk Images, each with its volumes under it; the toolbar
// with View, the title, and Volume (+ and −), First Aid, Partition, Erase, Mount or Unmount
// and Info, each with its name under it; and the chosen disk or volume: its picture, name
// and kind, its capacity, the bar of what is used and free, and its figures.
//
// What would destroy data asks first, plainly, naming what will be lost; the running
// system's own volumes, and the disk they are on, cannot be erased, partitioned or deleted.
Window {
    id: window

    property string selected: ""
    readonly property var info: { disks.generation; return selected !== "" ? disks.info(selected) : ({}); }
    readonly property bool isDisk: info.kind === "disk"
    property bool onlyVolumes: false
    // The disk of the volume chosen last, to choose once it is deleted.
    property string lastParent: ""
    onInfoChanged: if (info.parent) lastParent = info.parent
    property bool sidebarShown: true
    // Disks shut in the sidebar, by path.
    property var collapsed: ({})

    function bytes(v) {
        if (v === undefined || v < 0) {
            return "—";
        }
        const units = ["bytes", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (v >= 1000 && i < 4) {
            v /= 1000;
            ++i;
        }
        return i === 0 ? Math.round(v) + " bytes" : v.toLocaleString(Qt.locale(), "f", 2) + " " + units[i];
    }
    function nameOf(path) {
        const item = disks.items.find(i => i.path === path);
        return item ? item.name : "";
    }
    function report(title, message) {
        resultAlert.title = title;
        resultAlert.message = message;
        resultAlert.open();
    }

    width: Math.min(Look.windowWidth, Screen.desktopAvailableWidth)
    height: Math.min(Look.windowHeight, Screen.desktopAvailableHeight)
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Disk Utility"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // The first volume is chosen at first, as Disk Utility opens on the startup volume.
    function selectAvailableDisk() {
        if (selected && disks.items.some(item => item.path === selected)) return;
        const first = disks.items.find(item => item.kind === "volume" && item.system) || disks.items[0];
        selected = first ? first.path : "";
    }
    Component.onCompleted: selectAvailableDisk()
    Connections {
        target: disks
        function onItemsChanged() { window.selectAvailableDisk(); }
        function onFinished(operation, path, ok, message) {
            firstAid.finishedStep(operation, path, ok, message);
            if (operation === "check" || operation === "repair") {
                return;
            }
            if (!ok && message !== "") {
                const verbs = { mount: "mounted", unmount: "unmounted", eject: "ejected", erase: "erased",
                                partition: "partitioned", delete: "deleted", open: "opened" };
                window.report("“" + (window.nameOf(path) || "The disk") + "” couldn't be " + (verbs[operation] || "changed") + ".", message);
            } else if (ok && operation === "delete") {
                // The volume gone, its disk is chosen, as Disk Utility does.
                const disk = window.lastParent;
                if (disk !== "") {
                    window.selected = disk;
                }
            } else if (ok && operation === "open") {
                window.selected = message;
            }
        }
    }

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

    readonly property var panel: Tokens.sidebarLooks.panel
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

        WindowFrame {
            id: windowFrame
            anchors.fill: parent

            WindowBackground {
                anchors.fill: parent
                sidebar: window.sidebarShown ? sidebar : null
            }

            Overview {
                x: window.sidebarShown ? 0 : -Look.sidebarWidth + 20
                y: Look.toolbarHeight
                width: parent.width
                height: parent.height - y
                host: window
                info: window.info
            }

            Column {
                visible: !disks.items.length && !disks.busy
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: toolbar.x / 2
                spacing: 8
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Look.pictureSize
                    height: width
                    source: "qrc:/images/drive-internal.svg"
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No Disks Available"
                    font.pixelSize: Look.nameSize
                    font.weight: Font.DemiBold
                    color: Tokens.colors.labelsPrimary
                }
                Text {
                    text: "Connect a drive or check the system storage service."
                    font.pixelSize: WindowMetrics.body
                    color: Tokens.colors.labelsSecondary
                }
            }

            // The toolbar.
            Item {
                id: toolbar
                x: window.sidebarShown ? Look.sidebarWidth : 0
                width: parent.width - x
                height: Look.toolbarHeight

                WindowMover {
                    anchors.fill: parent
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.colors.labelsQuaternary
                }

                Labeled {
                    id: viewButton
                    x: window.sidebarShown ? 0 : 80
                    label: "View"
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Look.toolbarCentre - height / 2
                        SidebarToggle {
                            style: GlassButton.Flat
                            shown: window.sidebarShown
                            onToggleRequested: window.sidebarShown = !window.sidebarShown
                        }
                        GlassButton {
                            width: 18
                            style: GlassButton.Flat
                            glyph: "chevronDown"
                            glyphSize: 11
                            Accessible.name: "View Options"
                            onClicked: viewMenu.popup(parent, 0, height)
                        }
                    }
                }
                Text {
                    x: viewButton.x + viewButton.width + 8
                    y: Look.toolbarCentre - height / 2
                    text: "Disk Utility"
                    font.pixelSize: Tokens.windowLooks.toolbar.titleFont.size
                    font.weight: Font.Bold
                    color: Tokens.colors.windowTitle
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 0
                    spacing: 0

                    Labeled {
                        width: 76
                        label: "Volume"
                        ToolbarGroup {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Look.toolbarCentre - height / 2
                            controlSize: Design.Large
                            divided: true
                            ToolbarButton {
                                Accessible.name: qsTr("Add Volume")
                                controlSize: Design.Large
                                icon.source: "qrc:/symbols/plus.svg"
                                enabled: { disks.generation; return !disks.busy && window.partitionDisk() !== "" && disks.info(window.partitionDisk()).canPartition === true; }
                                onClicked: partitionSheet.openFor(window.partitionDisk())
                                ToolTip { text: "Add a volume"; visible: parent.hovered }
                            }
                            ToolbarButton {
                                Accessible.name: qsTr("Delete Volume")
                                controlSize: Design.Large
                                icon.source: "qrc:/symbols/minus.svg"
                                enabled: !disks.busy && !window.isDisk && window.info.canDelete === true
                                onClicked: deleteAlert.open()
                                ToolTip { text: "Delete the volume"; visible: parent.hovered }
                            }
                        }
                    }
                    Labeled {
                        label: "First Aid"
                        width: 66
                        Button {
                            symbol: "firstaid"
                            enabled: !disks.busy && !window.isDisk && window.info.canCheck === true
                            onClicked: firstAid.ask()
                        }
                    }
                    Labeled {
                        label: "Partition"
                        width: 58
                        Button {
                            symbol: "partition"
                            enabled: !disks.busy && window.isDisk && window.info.canPartition === true
                            onClicked: partitionSheet.openFor(window.selected)
                        }
                    }
                    Labeled {
                        label: "Erase"
                        width: 52
                        Button {
                            symbol: "erase"
                            enabled: !disks.busy && window.info.canErase === true
                            onClicked: eraseSheet.openFor(window.selected)
                        }
                    }
                    Labeled {
                        label: window.isDisk ? "Eject" : window.info.mounted ? "Unmount" : "Mount"
                        width: 74
                        Button {
                            symbol: window.isDisk ? "eject" : window.info.mounted ? "unmount" : "mount"
                            // One at a time: a second click while the first is asked of UDisks would ask again.
                            enabled: !disks.busy && (window.isDisk ? window.info.canEject === true : (window.info.canMount === true || window.info.canUnmount === true))
                            onClicked: {
                                if (window.isDisk) {
                                    disks.eject(window.selected);
                                } else if (window.info.mounted) {
                                    disks.unmount(window.selected);
                                } else {
                                    disks.mount(window.selected);
                                }
                            }
                        }
                    }
                    Labeled {
                        label: "Info"
                        width: 52
                        Button {
                            symbol: "info"
                            enabled: window.selected !== ""
                            onClicked: infoSheet.open()
                        }
                    }
                }
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown
                width: Look.sidebarWidth
                height: parent.height
                host: window
            }

            WindowControls {
                x: Look.controlsX - Tokens.windowLooks.standard.padding
                y: Look.controlsY - height / 2
            }

            // Busy with a long operation: a turning circle at the toolbar's right.
            ProgressCircle {
                visible: disks.busy
                indeterminate: true
                controlSize: Design.Small
                x: toolbar.x + 50 + 8 + 100
                y: Look.toolbarCentre - height / 2
            }
        }
    }

    // The disk a new volume would go on: the one chosen, or the chosen volume's.
    function partitionDisk() {
        if (isDisk) {
            return selected;
        }
        return info.parent || "";
    }

    Menu {
        id: viewMenu
        popupType: T.Popup.Window
        MenuItem {
            text: "Show Only Volumes"
            checkable: true
            checked: window.onlyVolumes
            onTriggered: window.onlyVolumes = true
        }
        MenuItem {
            text: "Show All Devices"
            checkable: true
            checked: !window.onlyVolumes
            onTriggered: window.onlyVolumes = false
        }
        MenuSeparator {}
        MenuItem {
            text: window.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            onTriggered: window.sidebarShown = !window.sidebarShown
        }
    }

    // A toolbar button with its name under it.
    component Labeled: Item {
        id: labeled
        property string label
        default property alias inner: holder.data
        width: Look.buttonWidth
        height: Look.toolbarHeight
        Item {
            id: holder
            anchors.fill: parent
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.labelY - height / 2
            text: labeled.label
            font.pixelSize: WindowMetrics.caption
            color: Tokens.colors.labelsSecondary
            opacity: holder.children.length > 0 && holder.children[0].enabled === false ? 0.5 : 1
        }
    }
    component Button: ToolbarButton {
        Accessible.name: parent && parent.parent && parent.parent.label ? parent.parent.label : symbol
        property string symbol
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.toolbarCentre - height / 2
        controlSize: Design.Large
        icon.source: "qrc:/symbols/" + symbol + ".svg"
    }

    FirstAid {
        id: firstAid
        host: window
        parent: windowFrame.surfaceItem
    }
    EraseSheet {
        id: eraseSheet
        host: window
        parent: windowFrame.surfaceItem
    }
    PartitionSheet {
        id: partitionSheet
        host: window
        parent: windowFrame.surfaceItem
    }
    InfoSheet {
        id: infoSheet
        host: window
        parent: windowFrame.surfaceItem
    }
    Alert {
        id: deleteAlert
        parent: windowFrame.surfaceItem
        title: "Delete “" + (window.info.name || "") + "”?"
        message: "Deleting this volume will permanently erase all data stored on it, and give its space back to the disk. You can't undo this action."
        buttons: ["Delete", "Cancel"]
        defaultButton: 1
        destructiveButton: 0
        onButtonClicked: index => {
            if (index === 0) {
                disks.deletePartition(window.selected);
            }
        }
    }
    Alert {
        id: resultAlert
        parent: windowFrame.surfaceItem
        buttons: ["OK"]
    }
    Dialogs.FileDialog {
        id: openDialog
        title: "Open Disk Image"
        currentFolder: StandardPaths.writableLocation(StandardPaths.HomeLocation)
        nameFilters: ["Disk images (*.img *.iso *.raw *.bin)", "All files (*)"]
        onAccepted: disks.openImage(selectedFile)
    }
    function openImage() {
        openDialog.open();
    }
    function showInfo() { infoSheet.open(); }
    function runFirstAid() { firstAid.ask(); }
    function partition() { partitionSheet.openFor(selected); }
    function eraseSelected() { eraseSheet.openFor(selected); }
    function deleteSelected() { deleteAlert.open(); }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}

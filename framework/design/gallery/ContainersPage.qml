pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// The containers in every state the kit draws, laid out as the kit's pages: Liquid Wave,
// menus, popovers and tool tips, alerts, sheets and notifications, window chrome and
// toolbars, sidebars, lists and tables. `page` is "containers" for all of them,
// "containers-<section>" for one (glass, menus, popovers, alerts, windows, sidebars,
// lists), or "form" for a whole window with a sidebar and a settings form (FormPage.qml).
//
// Popups (menus, popovers, alerts, tool tips) are opened where they are laid out, and
// only while their section is shown.
Column {
    id: gallery

    property bool dark
    property string page: "containers"

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    // Symbols for the gallery, drawn for it: a document, a folder
    // and a square.
    readonly property url docSymbol: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0naHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmcnIHZpZXdCb3g9JzAgMCAxNiAxNic+PHBhdGggZD0nTTQgMS41aDVsMy41IDMuNXY5LjVoLTguNXonIGZpbGw9J25vbmUnIHN0cm9rZT0nYmxhY2snIHN0cm9rZS13aWR0aD0nMS40JyBzdHJva2UtbGluZWpvaW49J3JvdW5kJy8+PHBhdGggZD0nTTkgMS41djMuNWgzLjUnIGZpbGw9J25vbmUnIHN0cm9rZT0nYmxhY2snIHN0cm9rZS13aWR0aD0nMS40JyBzdHJva2UtbGluZWpvaW49J3JvdW5kJy8+PC9zdmc+"
    readonly property url folderSymbol: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0naHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmcnIHZpZXdCb3g9JzAgMCAxNiAxNic+PHBhdGggZD0nTTEuNSAzLjVoNC41bDEuNSAxLjVoN3Y4LjVoLTEzeicgZmlsbD0nbm9uZScgc3Ryb2tlPSdibGFjaycgc3Ryb2tlLXdpZHRoPScxLjQnIHN0cm9rZS1saW5lam9pbj0ncm91bmQnLz48cGF0aCBkPSdNMS41IDYuNWgxMycgc3Ryb2tlPSdibGFjaycgc3Ryb2tlLXdpZHRoPScxLjQnLz48L3N2Zz4="
    readonly property url squareSymbol: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0naHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmcnIHZpZXdCb3g9JzAgMCAxNiAxNic+PHJlY3QgeD0nMicgeT0nMicgd2lkdGg9JzEyJyBoZWlnaHQ9JzEyJyByeD0nMycgZmlsbD0nbm9uZScgc3Ryb2tlPSdibGFjaycgc3Ryb2tlLXdpZHRoPScxLjYnLz48L3N2Zz4="

    function shows(section) {
        return page === "containers" || page === "containers-" + section;
    }

    spacing: 16

    component Caption: Text {
        property bool heading: false

        color: gallery.colors.labelsSecondary
        font: heading ? Tokens.title3Emphasized : Tokens.subheadlineRegular
    }

    // A row: its name, then its cells.
    component Line: Row {
        id: line

        property string name
        property real rowHeight: 32
        default property alias cells: holder.data

        Caption {
            width: 140
            height: line.rowHeight
            verticalAlignment: Text.AlignVCenter
            text: line.name
        }
        Row {
            id: holder

            spacing: 16
        }
    }

    FormPage {
        visible: gallery.page === "form"
        dark: gallery.dark
        docSymbol: gallery.docSymbol
        folderSymbol: gallery.folderSymbol
    }

    // ---------------------------------------------------------------- Liquid Wave
    Column {
        visible: gallery.shows("glass")
        spacing: 12

        Caption { heading: true; text: "Liquid Wave (Materials)" }
        Row {
            spacing: 40
            leftPadding: 40
            topPadding: 20
            bottomPadding: 50

            LiquidWave { width: 160; height: 160; size: LiquidWave.Large; dark: gallery.dark }
            LiquidWave { width: 160; height: 160; size: LiquidWave.Medium; dark: gallery.dark }
            LiquidWave { width: 48; height: 48; size: LiquidWave.Small; dark: gallery.dark }
            LiquidWave { width: 48; height: 48; size: LiquidWave.Small; primary: true; dark: gallery.dark }
        }
    }

    // ---------------------------------------------------------------- menus
    Column {
        visible: gallery.shows("menus")
        spacing: 12

        Caption { heading: true; text: "Menu (Menus / Menu, on _Menu BG)" }
        Row {
            spacing: 40

            // The kit's Menu, row for row.
            MenuBackground {
                width: 250
                height: menuColumn.implicitHeight + Tokens.menuLooks.padding[0] + Tokens.menuLooks.padding[2]
                dark: gallery.dark

                Column {
                    id: menuColumn

                    x: Tokens.menuLooks.padding[3]
                    y: Tokens.menuLooks.padding[0]
                    width: parent.width - Tokens.menuLooks.padding[1] - Tokens.menuLooks.padding[3]

                    MenuItem { width: parent.width; dark: gallery.dark; text: "Undo"; icon.source: gallery.docSymbol; shortcut: "⌃Z"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Redo"; icon.source: gallery.docSymbol; shortcut: "⌃⇧Z"; hasSymbolColumn: true }
                    MenuSeparator { width: parent.width; dark: gallery.dark }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Paste"; icon.source: gallery.docSymbol; shortcut: "⌃V"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Paste and Match Style"; icon.source: gallery.docSymbol; shortcut: "⌃⌥⇧V"; hasSymbolColumn: true; highlighted: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Delete"; icon.source: gallery.docSymbol; shortcut: "⌫"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Select All"; icon.source: gallery.docSymbol; shortcut: "⌃A"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Paste as Quotation"; shortcut: "⌃⇧V"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Add Link"; shortcut: "⌃K"; hasSymbolColumn: true; enabled: false }
                    MenuSeparator { width: parent.width; dark: gallery.dark }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Find"; icon.source: gallery.docSymbol; hasSymbolColumn: true; hasSubmenu: true }
                    MenuSeparator { width: parent.width; dark: gallery.dark }
                    MenuHeader { width: parent.width; dark: gallery.dark; text: "Header" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Dictation"; shortcut: "D"; hasSymbolColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Emoji"; icon.source: gallery.docSymbol; shortcut: "E"; hasSymbolColumn: true }
                }
            }

            // Every variant of _Menu Item: plain, checked, mixed, highlighted, disabled,
            // with a shortcut, with a submenu, in a menu with a checkmark column.
            MenuBackground {
                width: 250
                height: variants.implicitHeight + Tokens.menuLooks.padding[0] + Tokens.menuLooks.padding[2]
                dark: gallery.dark

                Column {
                    id: variants

                    x: Tokens.menuLooks.padding[3]
                    y: Tokens.menuLooks.padding[0]
                    width: parent.width - Tokens.menuLooks.padding[1] - Tokens.menuLooks.padding[3]

                    MenuItem { width: parent.width; dark: gallery.dark; text: "Plain"; hasCheckColumn: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Checked"; hasCheckColumn: true; checkable: true; checked: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Mixed"; hasCheckColumn: true; checkable: true; mixed: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Highlighted"; hasCheckColumn: true; checkable: true; checked: true; highlighted: true; shortcut: "⌃H" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Disabled"; hasCheckColumn: true; checkable: true; checked: true; enabled: false; shortcut: "⌃D" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Shortcut"; hasCheckColumn: true; shortcut: "⌃⌥⇧A" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Submenu"; hasCheckColumn: true; hasSubmenu: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Submenu, highlighted"; hasCheckColumn: true; hasSubmenu: true; highlighted: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Submenu, open"; hasCheckColumn: true; hasSubmenu: true; submenuOpen: true }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Submenu, disabled"; hasCheckColumn: true; hasSubmenu: true; enabled: false }
                    MenuSeparator { width: parent.width; dark: gallery.dark }
                    MenuHeader { width: parent.width; dark: gallery.dark; text: "Header" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Small size"; controlSize: Design.Small; shortcut: "⌃S" }
                    MenuItem { width: parent.width; dark: gallery.dark; text: "Mini size"; controlSize: Design.Mini; shortcut: "⌃M" }
                }
            }

            // A real menu (Qt's Menu, opened as a popup): its width from its widest row,
            // the checkmark column because it has a checkable item.
            // Opened once everything is made, not by a binding on `visible`: a Menu refuses
            // to show while it has no parent item yet ("cannot show menu: parent is
            // null"), which it may not have when the binding is first evaluated.
            Item {
                id: menuHolder

                readonly property bool showing: gallery.visible && gallery.shows("menus")

                function place() {
                    if (showing)
                        realMenu.open();
                    else
                        realMenu.close();
                }

                width: 230
                height: 200
                onShowingChanged: place()
                Component.onCompleted: place()

                Menu {
                    id: realMenu

                    parent: menuHolder
                    dark: gallery.dark
                    closePolicy: Menu.NoAutoClose

                    MenuItem { text: "New Window"; shortcut: "⌃N" }
                    MenuItem { text: "Show Sidebar"; checkable: true; checked: true; shortcut: "⌃⌥S" }
                    MenuSeparator {}
                    MenuItem { text: "Close"; shortcut: "⌃W" }
                }
            }
        }
    }

    // ---------------------------------------------------------------- popovers
    Column {
        visible: gallery.shows("popovers")
        spacing: 12

        Caption { heading: true; text: "Popover: the twelve arrow directions" }
        Grid {
            columns: 6
            spacing: 24

            Repeater {
                model: ["North Left", "North Center", "North Right", "East Top", "East Middle", "East Bottom",
                        "South Right", "South Center", "South Left", "West Top", "West Middle", "West Bottom"]

                Column {
                    id: cell

                    required property string modelData
                    required property int index

                    spacing: 4

                    Caption { text: cell.modelData }
                    Item {
                        width: 130
                        height: 130

                        Popover {
                            visible: gallery.visible && gallery.shows("popovers")
                            arrowDirection: cell.index
                            dark: gallery.dark
                            closePolicy: Popover.NoAutoClose

                            Item {
                                implicitWidth: 120
                                implicitHeight: 120
                            }
                        }
                    }
                }
            }
        }

        Caption { heading: true; text: "Tool tip (Tooltips / Tooltip)" }
        Item {
            width: 160
            height: 40

            Item {
                id: tipAnchor

                width: 120
                height: 0

                ToolTip {
                    visible: gallery.visible && gallery.shows("popovers")
                    text: "This is a tooltip."
                    dark: gallery.dark
                    closePolicy: ToolTip.NoAutoClose
                    x: 0
                    y: 8
                }
            }
        }
    }

    // ---------------------------------------------------------------- alerts
    Column {
        visible: gallery.shows("alerts")
        spacing: 12

        Caption { heading: true; text: "Alert (Stacked, Side-by-side), with the suppression checkbox; Notification; Sheet" }
        Row {
            spacing: 32

            Item {
                width: 260
                height: stacked.height

                Alert {
                    id: stacked

                    visible: gallery.visible && gallery.shows("alerts")
                    x: 0
                    y: 0
                    modal: false
                    closePolicy: Alert.NoAutoClose
                    dark: gallery.dark
                    title: "Save this message as a draft?"
                    message: "This message has not been sent and contains unsaved changes. You can save it as a draft to work on later."
                    buttons: ["Save", "Don’t Save", "Cancel"]
                    destructiveButton: 1
                }
            }
            Column {
                spacing: 32

                Item {
                    width: 260
                    height: side.height

                    Alert {
                        id: side

                        visible: gallery.visible && gallery.shows("alerts")
                        x: 0
                        y: 0
                        modal: false
                        closePolicy: Alert.NoAutoClose
                        dark: gallery.dark
                        title: "Save this message as a draft?"
                        message: "This message has not been sent and contains unsaved changes. You can save it as a draft to work on later."
                        buttons: ["Label", "Label"]
                        defaultButton: 1
                    }
                }
                Item {
                    width: 260
                    height: suppress.height

                    Alert {
                        id: suppress

                        visible: gallery.visible && gallery.shows("alerts")
                        x: 0
                        y: 0
                        modal: false
                        closePolicy: Alert.NoAutoClose
                        dark: gallery.dark
                        title: "Empty the Trash?"
                        message: "You can’t undo this action."
                        showsSuppression: true
                        buttons: ["Cancel", "Empty Trash"]
                        defaultButton: -1
                        destructiveButton: 1
                    }
                }
            }
            Column {
                spacing: 32

                Notification {
                    dark: gallery.dark
                    icon.source: gallery.squareSymbol
                    title: "Elit Dapibus Ligula Sit"
                    text: "Maecenas faucibus mollis interdum. Morbi leo risus."
                    time: "now"
                }
                Item {
                    width: 300
                    height: 300

                    Sheet {
                        visible: gallery.visible && gallery.shows("alerts")
                        anchors.centerIn: undefined
                        x: 0
                        y: 0
                        width: 300
                        height: 300
                        modal: false
                        dim: false
                        closePolicy: Sheet.NoAutoClose
                        dark: gallery.dark
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- windows
    Column {
        visible: gallery.shows("windows")
        spacing: 12

        Caption { heading: true; text: "Window Controls" }
        Line {
            name: "Standard"
            WindowControls { dark: gallery.dark; windowActive: true; acts: false }
            WindowControls { dark: gallery.dark; windowActive: false; acts: false }
            WindowControls { dark: gallery.dark; windowActive: true; acts: false; showsMarks: true }
        }
        Line {
            name: "Utility"
            WindowControls { style: WindowControls.Utility; dark: gallery.dark; windowActive: true; acts: false }
            WindowControls { style: WindowControls.Utility; dark: gallery.dark; windowActive: false; acts: false }
            WindowControls { style: WindowControls.Utility; dark: gallery.dark; windowActive: true; acts: false; showsMarks: true }
        }

        Caption { heading: true; text: "Title bar, window title" }
        Line {
            name: "Title Bar"
            rowHeight: 40
            TitleBar { dark: gallery.dark; windowActive: true; title: "Title"; symbolSource: gallery.folderSymbol }
            TitleBar { dark: gallery.dark; windowActive: false; title: "Title" }
        }
        Line {
            name: "Window Title"
            rowHeight: 40
            WindowTitle { dark: gallery.dark; text: "Title"; symbolSource: gallery.folderSymbol }
            WindowTitle { dark: gallery.dark; text: "Title"; subtitle: "Subtitle — Edited" }
        }

        Caption { heading: true; text: "Toolbar buttons (Window / Button) and groups (Window / Button Group)" }
        Repeater {
            model: [{ name: "Medium", size: Design.Medium }, { name: "XL", size: Design.XL }]

            Line {
                id: sizeLine

                required property var modelData

                name: modelData.name
                rowHeight: 40
                ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol }
                ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol; down: true }
                ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol; enabled: false }
                ToolbarGroup {
                    controlSize: sizeLine.modelData.size
                    dark: gallery.dark
                    ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol }
                    ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol; checkable: true; checked: true }
                    ToolbarButton { controlSize: sizeLine.modelData.size; dark: gallery.dark; icon.source: gallery.squareSymbol; enabled: false }
                }
            }
        }

        Caption { heading: true; text: "Toolbar; utility panel" }
        Row {
            spacing: 32

            Rectangle {
                width: 420
                height: toolbar.height
                radius: Tokens.windowTitlebarRadius
                color: gallery.colors.windowBackground

                Toolbar {
                    id: toolbar

                    width: parent.width
                    dark: gallery.dark
                    title: "Folder 2"
                    ToolbarGroup {
                        controlSize: Design.XL
                        dark: gallery.dark
                        ToolbarButton { controlSize: Design.XL; dark: gallery.dark; icon.source: gallery.squareSymbol }
                        ToolbarButton { controlSize: Design.XL; dark: gallery.dark; icon.source: gallery.folderSymbol }
                    }
                    trailing: [
                        ToolbarButton { controlSize: Design.XL; dark: gallery.dark; icon.source: gallery.docSymbol }
                    ]
                }
            }
            UtilityPanel {
                width: 300
                height: 300
                dark: gallery.dark
                windowActive: true
                title: "Title"
            }
        }
    }

    // ---------------------------------------------------------------- sidebars
    Column {
        visible: gallery.shows("sidebars")
        spacing: 12

        Caption { heading: true; text: "Sidebar items (Sidebars / Item, Folder, Section Header)" }
        Row {
            spacing: 24

            Repeater {
                model: [{ name: "Small", size: Design.Small }, { name: "Medium", size: Design.Medium },
                        { name: "Large", size: Design.Large }]

                Column {
                    id: sizeColumn

                    required property var modelData

                    width: 270

                    Caption { text: sizeColumn.modelData.name }
                    SidebarSectionHeader { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; text: "Section Title"; detail: "Detail" }
                    SidebarSectionHeader { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; text: "Section Title, faint"; faint: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Default"; detail: "Detail"; icon.source: gallery.squareSymbol }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Selected"; detail: "Detail"; icon.source: gallery.squareSymbol; highlighted: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Selected, faint"; detail: "Detail"; icon.source: gallery.squareSymbol; highlighted: true; faintSelection: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: false; text: "Selected, other window"; icon.source: gallery.squareSymbol; highlighted: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Disabled"; detail: "Detail"; icon.source: gallery.squareSymbol; enabled: false }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Image"; detail: "12"; icon.source: gallery.folderSymbol; iconIsSymbol: false }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Folder, open"; icon.source: gallery.folderSymbol; expandable: true; expanded: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Level 1"; icon.source: gallery.folderSymbol; expandable: true; level: 1; highlighted: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Level 2"; detail: "Detail"; icon.source: gallery.folderSymbol; level: 2 }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Folder, closed"; icon.source: gallery.folderSymbol; expandable: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Badge"; detail: "7"; detailBadge: true; icon.source: gallery.squareSymbol; highlighted: true }
                    SidebarItem { width: parent.width; controlSize: sizeColumn.modelData.size; dark: gallery.dark; windowActive: true; text: "Leading"; trailingSymbol: gallery.squareSymbol; leading: Rectangle { width: 14; height: 14; radius: 3.5; color: "#ff3b30" } }
                    Row {
                        spacing: 8
                        leftPadding: 10
                        GlassButton { glyph: "chevronLeft" }
                        GlassButton { glyph: "magnifier" }
                        GlassButton { text: "Today" }
                        GlassButton { style: GlassButton.Flat; symbol: gallery.squareSymbol; checked: true }
                        GlassButton { glyph: "chevronRight"; enabled: false }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- lists
    Column {
        visible: gallery.shows("lists")
        spacing: 12

        Caption { heading: true; text: "Column Header" }
        Row {
            ColumnHeader { width: 150; dark: gallery.dark; first: true; sorted: true; text: "Label"; sortOrder: Qt.DescendingOrder }
            ColumnHeader { width: 150; dark: gallery.dark; sorted: false; text: "Label" }
            ColumnHeader { width: 150; dark: gallery.dark; sorted: false; text: "Label" }
        }
        Row {
            ColumnHeader { width: 150; dark: gallery.dark; first: true; text: "Label" }
            ColumnHeader { width: 150; dark: gallery.dark; sorted: true; text: "Label"; sortOrder: Qt.AscendingOrder }
            ColumnHeader { width: 150; dark: gallery.dark; text: "Label" }
        }

        Caption { heading: true; text: "List Item (Primary Column + Secondary Columns)" }
        Column {
            width: 450

            GroupTitle { dark: gallery.dark; text: "Group Title" }
            Repeater {
                model: [
                    { text: "None", selected: false, active: true, alternate: false, folder: false, level: 0 },
                    { text: "Alternating Gray", selected: false, active: true, alternate: true, folder: false, level: 0 },
                    { text: "Selected", selected: true, active: true, alternate: false, folder: false, level: 0 },
                    { text: "Selected Inactive", selected: true, active: false, alternate: false, folder: false, level: 0 },
                    { text: "Folder", selected: false, active: true, alternate: false, folder: true, level: 0 },
                    { text: "Folder, level 1", selected: false, active: true, alternate: true, folder: true, level: 1 },
                    { text: "Selected folder, level 2", selected: true, active: true, alternate: false, folder: true, level: 2 },
                    { text: "File, level 3", selected: false, active: true, alternate: true, folder: false, level: 3 }
                ]

                ListItem {
                    required property var modelData

                    width: 450
                    dark: gallery.dark
                    windowActive: modelData.active
                    text: modelData.text
                    icon.source: modelData.folder ? gallery.folderSymbol : gallery.docSymbol
                    highlighted: modelData.selected
                    alternate: modelData.alternate
                    expandable: modelData.folder
                    expanded: modelData.folder
                    level: modelData.level
                    columns: ["Label", "Label"]
                    columnWidths: [100, 100]
                }
            }
        }

        Caption { heading: true; text: "Group Box; leading and trailing accessories" }
        Row {
            spacing: 32

            GroupBox {
                width: 200
                height: 200
                dark: gallery.dark
                title: "Group"
            }
            Column {
                spacing: 12

                LeadingAccessory { dark: gallery.dark; title: "Title"; subtitle: "Subtitle" }
                LeadingAccessory { dark: gallery.dark; title: "Title"; checkable: true; checked: true; iconSource: gallery.squareSymbol; iconColorName: "accentsBlue" }
                LeadingAccessory { dark: gallery.dark; title: "Title"; checkable: true; checked: true; iconSource: gallery.squareSymbol; iconSize: AccessoryIcon.Large; iconColorName: "accentsOrange" }
                LeadingAccessory { dark: gallery.dark; title: "Title"; disclosable: true; iconSource: gallery.squareSymbol; iconColorName: "accentsGreen" }
            }
            Column {
                spacing: 12

                TrailingAccessory { dark: gallery.dark; text: "Label" }
                TrailingAccessory { dark: gallery.dark; text: "Label"; kind: TrailingAccessory.Disclosure }
                TrailingAccessory { dark: gallery.dark; text: "Label"; kind: TrailingAccessory.Info }
                TrailingAccessory { dark: gallery.dark; text: "Label"; kind: TrailingAccessory.More }
            }
            Grid {
                columns: 8
                spacing: 8

                Repeater {
                    model: ["accentsRed", "accentsOrange", "accentsYellow", "accentsGreen", "accentsMint", "accentsTeal",
                            "accentsCyan", "accentsBlue", "accentsIndigo", "accentsPurple", "accentsPink", "accentsBrown"]

                    AccessoryIcon {
                        required property string modelData

                        dark: gallery.dark
                        colorName: modelData
                        source: gallery.squareSymbol
                    }
                }
            }
        }
    }
}

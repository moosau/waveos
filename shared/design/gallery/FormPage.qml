import QtQuick
import WaveOS.Design

// A whole window as the kit's Examples / Form draws one, made of the containers: a
// sidebar of folders on its glass, a toolbar with the window's title, and a settings form
// of grouped rows (FormSection, FormRow), each a label at the start and a control or a
// value at the end. To set beside renders/Examples__Examples_Form__2548-2849.png.
Item {
    id: page

    property bool dark
    property url docSymbol
    property url folderSymbol

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var form: Tokens.formLooks

    implicitWidth: 900
    implicitHeight: 760

    // The window.
    KitShadow {
        anchors.fill: window
        shadows: Tokens.windowShadow
        radius: Tokens.windowRadius
    }
    Rectangle {
        id: window

        anchors.fill: parent
        anchors.margins: 1
        radius: Tokens.windowRadius
        color: page.colors.windowBackground
    }

    SidebarPanel {
        id: sidebar

        height: parent.height
        dark: page.dark
        windowActive: true

        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol; level: 0 }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; windowActive: true; text: "Label"; icon.source: page.folderSymbol; highlighted: true }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol }
        SidebarSectionHeader { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Section Header" }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol }
        SidebarItem { width: parent.width; controlSize: Design.Small; dark: page.dark; text: "Label"; icon.source: page.folderSymbol }
    }

    Column {
        x: sidebar.width
        width: parent.width - sidebar.width

        Toolbar {
            width: parent.width
            dark: page.dark
            title: "Title"
            ToolbarGroup {
                controlSize: Design.XL
                dark: page.dark
                ToolbarButton { controlSize: Design.XL; dark: page.dark; icon.source: page.docSymbol }
                ToolbarButton { controlSize: Design.XL; dark: page.dark; icon.source: page.folderSymbol }
            }
        }

        Column {
            width: parent.width
            topPadding: page.form.contentPadding[0]
            leftPadding: page.form.contentPadding[3]
            rightPadding: page.form.contentPadding[1]
            spacing: page.form.sectionSpacing

            FormSection {
                width: parent.width - parent.leftPadding - parent.rightPadding
                dark: page.dark

                FormRow {
                    dark: page.dark
                    title: "Button"
                    PushButton { dark: page.dark; windowActive: true; text: "Label"; style: PushButton.Borderless }
                    PushButton { dark: page.dark; windowActive: true; text: "Label" }
                }
                FormRow {
                    dark: page.dark
                    title: "Checkboxes"
                    CheckBox { dark: page.dark; windowActive: true; text: "Item"; checked: true }
                    CheckBox { dark: page.dark; windowActive: true; text: "Item" }
                }
                FormRow {
                    dark: page.dark
                    title: "Detail + Disclosure"
                    TrailingAccessory { dark: page.dark; text: "Label"; kind: TrailingAccessory.Disclosure }
                }
                FormRow {
                    dark: page.dark
                    title: "Detail"
                    TrailingAccessory { dark: page.dark; text: "Label" }
                }
                FormRow {
                    dark: page.dark
                    title: "Detail + Info"
                    TrailingAccessory { dark: page.dark; text: "Label"; kind: TrailingAccessory.Info }
                }
                FormRow {
                    dark: page.dark
                    title: "Detail + Menu"
                    TrailingAccessory { dark: page.dark; text: "Label"; kind: TrailingAccessory.More }
                }
                FormRow {
                    dark: page.dark
                    title: "Radio Button"
                    RadioButton { dark: page.dark; windowActive: true; text: "Option 1"; checked: true }
                    RadioButton { dark: page.dark; windowActive: true; text: "Option 2" }
                }
                FormRow {
                    dark: page.dark
                    title: "Switch"
                    Switch { dark: page.dark; windowActive: true; checked: true; controlSize: Design.Mini }
                }
            }

            FormSection {
                width: parent.width - parent.leftPadding - parent.rightPadding
                dark: page.dark
                title: "Section"

                FormRow {
                    dark: page.dark
                    title: "Title"
                    subtitle: "Subtitle"
                    TrailingAccessory { dark: page.dark; text: "Title" }
                }
                FormRow {
                    dark: page.dark
                    title: "Checkbox + Small Icon"
                    iconSource: page.docSymbol
                    iconColorName: "accentsBlue"
                    Switch { dark: page.dark; windowActive: true; controlSize: Design.Mini }
                }
                FormRow {
                    dark: page.dark
                    title: "Large Icon"
                    iconSource: page.folderSymbol
                    iconColorName: "accentsOrange"
                    iconSize: AccessoryIcon.Large
                    TrailingAccessory { dark: page.dark; text: "Label"; kind: TrailingAccessory.Disclosure }
                }
                FormRow {
                    dark: page.dark
                    title: "Title"
                    TrailingAccessory { dark: page.dark; text: "Radio Buttons" }
                    below: [
                        RadioButton { dark: page.dark; windowActive: true; text: "Option 1"; checked: true },
                        RadioButton { dark: page.dark; windowActive: true; text: "Option 2" }
                    ]
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// View > Show View Options: a utility panel titled with the folder's name, as WaveOS has
// it, whose choices apply to the window's view at once. For every view, Group By and Sort
// By; for the icon view also the icons' size, the grid's spacing, the names' size and
// whether they are under the icons or at their right, and whether files show a picture of
// their content. (Its figures are WaveOS's, with the kit's controls.)
FilesPanel {
    id: panel

    required property FileBrowser host

    readonly property bool iconView: host.viewMode === 0
    readonly property var groupChoices: [
        { name: "None", value: 0 },
        { name: "Kind", value: 1 },
        { name: "Date Last Opened", value: 2 },
        { name: "Date Modified", value: 3 },
        { name: "Date Created", value: 4 },
    ]
    readonly property var sortChoices: [
        { name: "Name", value: 0 },
        { name: "Kind", value: 3 },
        { name: "Date Modified", value: 1 },
        { name: "Size", value: 2 },
    ]

    utility: true
    title: host.title
    width: Look.viewOptionsWidth
    height: barHeight + bodyHeight
    minimumWidth: Look.viewOptionsWidth
    maximumWidth: Look.viewOptionsWidth

    // A choice of a few, on the kit's pop-up button.
    component Choice: PopUpButton {
        id: choice
        required property var choices
        required property var value
        signal chosen(var value)
        readonly property int chosenIndex: choices.findIndex(c => c.value === value)

        model: choices
        textRole: "name"
        currentIndex: chosenIndex
        displayText: chosenIndex >= 0 ? choices[chosenIndex].name : ""
        onActivated: index => choice.chosen(choice.choices[index].value)
        menu: Menu {
            Repeater {
                model: choice.choices
                MenuItem {
                    required property var modelData
                    required property int index
                    text: modelData.name
                    checkable: true
                    checked: index === choice.chosenIndex
                    onTriggered: {
                        choice.chosen(modelData.value);
                        checked = Qt.binding(() => index === choice.chosenIndex);
                    }
                }
            }
        }
    }

    component Label: Text {
        font.pixelSize: WindowMetrics.body
        color: Tokens.colors.labelsPrimary
    }

    component Rule: Rectangle {
        width: parent ? parent.width : 0
        height: 1
        color: Tokens.colors.labelsQuinary
    }

    Column {
        x: Look.viewOptionsPadding
        width: parent.width - 2 * Look.viewOptionsPadding
        topPadding: 14
        bottomPadding: 16
        spacing: 10

        Grid {
            columns: 2
            columnSpacing: 8
            rowSpacing: 8
            verticalItemAlignment: Grid.AlignVCenter

            Label { text: "Group By:" }
            Choice {
                width: 172
                choices: panel.groupChoices
                value: panel.host.useGroups ? panel.host.groupBy : 0
                onChosen: (value) => panel.host.setGroupBy(value)
            }
            Label { text: "Sort By:" }
            Choice {
                width: 172
                enabled: !panel.host.inRecents
                choices: panel.sortChoices
                value: panel.host.sortColumn
                onChosen: (value) => {
                    if (panel.host.sortColumn !== value)
                        panel.host.sortBy(value);
                }
            }
        }

        Column {
            width: parent.width
            spacing: 10
            visible: panel.iconView

            Rule {}

            Label { text: "Icon size: " + panel.host.iconSize + " × " + panel.host.iconSize }
            Row {
                width: parent.width
                spacing: 6
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    sourceSize: Qt.size(20, 20)
                    source: Look.sym("icons", Tokens.colors.labelsSecondary)
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 2 * 6 - 10 - 18
                    from: Look.iconSizeMinimum
                    to: Look.iconSizeMaximum
                    stepSize: 4
                    snapMode: T.Slider.SnapAlways
                    value: panel.host.iconSize
                    Accessible.name: qsTr("Icon Size")
                    onMoved: panel.host.setIconSize(value)
                }
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    sourceSize: Qt.size(36, 36)
                    source: Look.sym("icons", Tokens.colors.labelsSecondary)
                }
            }

            Label { text: "Grid spacing:" }
            Slider {
                width: parent.width
                from: 0
                to: 100
                stepSize: 5
                snapMode: T.Slider.SnapAlways
                value: panel.host.gridSpacing
                Accessible.name: qsTr("Grid Spacing")
                onMoved: panel.host.prefs.gridSpacing = value
            }

            Rule {}

            Row {
                spacing: 8
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Text size:" }
                Choice {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 70
                    choices: {
                        const out = [];
                        for (let size = Look.textSizeMinimum; size <= Look.textSizeMaximum; ++size)
                            out.push({ name: String(size), value: size });
                        return out;
                    }
                    value: panel.host.textSize
                    onChosen: (value) => panel.host.prefs.textSize = value
                }
            }

            Row {
                spacing: 12
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Label position:" }
                RadioButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bottom"
                    checked: !panel.host.labelRight
                    onToggled: if (checked) panel.host.prefs.labelRight = false
                }
                RadioButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Right"
                    checked: panel.host.labelRight
                    onToggled: if (checked) panel.host.prefs.labelRight = true
                }
            }

            CheckBox {
                text: "Show icon preview"
                checked: panel.host.showIconPreview
                onToggled: panel.host.prefs.showIconPreview = checked
            }

            Rule {}

            PushButton {
                anchors.right: parent.right
                text: "Restore Defaults"
                onClicked: {
                    panel.host.setIconSize(panel.host.atHome ? Look.homeIconSize : Look.iconSize);
                    panel.host.prefs.gridSpacing = Look.gridSpacingDefault;
                    panel.host.prefs.textSize = Look.iconLabelSize;
                    panel.host.prefs.labelRight = false;
                    panel.host.prefs.showIconPreview = true;
                }
            }
        }
    }
}

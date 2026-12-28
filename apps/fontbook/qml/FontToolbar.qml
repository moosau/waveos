pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFontBook

// Font Book's toolbar: the section's name with how many typefaces it has
// under it; at the end, each on its capsule of glass, the three views (grid, samples,
// list), the size slider between − and + with Info after it, and the search field. Without
// the sidebar, the sidebar button comes after the traffic lights. The room between moves
// the window.
Item {
    id: bar

    required property var host
    property real contentX: 0

    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function clearSearch() {
        search.text = "";
    }

    height: Look.toolbarHeight

    WindowMover {
        // Beside the sidebar, not over it: the sidebar's own top row moves the window
        // there, and the button on it takes the press.
        x: bar.host.sidebarShown ? bar.contentX : 0
        width: parent.width - x
    }

    SidebarToggle {
        visible: !bar.host.sidebarShown
        x: 84
        anchors.verticalCenter: parent.verticalCenter
        shown: bar.host.sidebarShown
        onToggleRequested: bar.host.toggleSidebar()
    }

    WindowTitle {
        x: bar.host.sidebarShown ? bar.contentX + Look.titleGap : 136
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, trailing.x - x - 12)
        clip: true
        text: bar.host.currentView === "list" && bar.host.selectedFamily !== "" ? bar.host.selectedFamily : bar.host.sectionTitle
        subtitle: bar.host.currentView === "list" && bar.host.familyEntry
                  ? bar.host.familyEntry.count + (bar.host.familyEntry.count === 1 ? " typeface" : " typefaces")
                  : bar.host.shownTypefaces + (bar.host.shownTypefaces === 1 ? " typeface" : " typefaces")
    }

    Row {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: Look.toolbarEnd
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.groupGap

        ToolbarGroup {
            controlSize: Look.toolbarSize
            anchors.verticalCenter: parent.verticalCenter
            ToolbarButton {
                Accessible.name: qsTr("Grid")
                controlSize: Look.toolbarSize
                icon.source: Look.sym("grid")
                checkable: true
                checked: bar.host.currentView === "grid"
                onClicked: bar.host.setView("grid")
                ToolTip { visible: parent.hovered; text: "Grid" }
            }
            ToolbarButton {
                Accessible.name: qsTr("Samples")
                controlSize: Look.toolbarSize
                icon.source: Look.sym("strips")
                checkable: true
                checked: bar.host.currentView === "samples"
                onClicked: bar.host.setView("samples")
                ToolTip { visible: parent.hovered; text: "Samples" }
            }
            ToolbarButton {
                Accessible.name: qsTr("List")
                controlSize: Look.toolbarSize
                icon.source: Look.sym("list")
                checkable: true
                checked: bar.host.currentView === "list"
                onClicked: bar.host.setView("list")
                ToolTip { visible: parent.hovered; text: "List" }
            }
        }

        // − slider + and Info, on one capsule.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: sizeRow.width
            height: sizeRow.height
            LiquidWave {
                anchors.fill: parent
                size: LiquidWave.Small
            }
            Row {
                id: sizeRow
                leftPadding: 4
                rightPadding: 4
                ToolbarButton {
                    Accessible.name: qsTr("Decrease Preview Size")
                    grouped: true
                    controlSize: Look.toolbarSize
                    width: Look.sliderButton
                    icon.source: Look.sym("minus")
                    onClicked: bar.host.setSize(bar.host.sliderValue - 0.1)
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.sliderWidth
                    controlSize: Design.Small
                    from: 0
                    to: 1
                    value: bar.host.sliderValue
                    onMoved: bar.host.setSize(value)
                }
                ToolbarButton {
                    Accessible.name: qsTr("Increase Preview Size")
                    grouped: true
                    controlSize: Look.toolbarSize
                    width: Look.sliderButton
                    icon.source: Look.sym("plus")
                    onClicked: bar.host.setSize(bar.host.sliderValue + 0.1)
                }
                ToolbarButton {
                    Accessible.name: qsTr("Font Information")
                    grouped: true
                    controlSize: Look.toolbarSize
                    icon.source: Look.sym("info")
                    checkable: true
                    checked: bar.host.currentView === "list" && bar.host.previewMode === "info"
                    enabled: bar.host.selectedFamily !== "" || bar.host.shownFamilies.length > 0
                    onClicked: {
                        if (bar.host.selectedFamily === "" && bar.host.shownFamilies.length > 0)
                            bar.host.select(bar.host.shownFamilies[0].family, 0);
                        if (bar.host.currentView === "list" && bar.host.previewMode === "info") {
                            bar.host.previewMode = "sample";
                        } else {
                            bar.host.previewMode = "info";
                            bar.host.setView("list");
                        }
                    }
                    ToolTip { visible: parent.hovered; text: "Font Information" }
                }
            }
        }

        SearchField {
            id: search
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(120, Math.min(Look.searchWidth, bar.width - bar.contentX - 520))
            toolbar: true
            controlSize: Look.toolbarSize
            onTextChanged: bar.host.searchText = text
            // As macOS: Escape empties the field first, then leaves it.
            Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
        }
    }
}

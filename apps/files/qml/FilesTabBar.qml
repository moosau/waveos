pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// The tab bar, under the toolbar while the window has more than one tab (or Window > Show
// Tab Bar is on): a button for each tab, sharing the bar's width, its folder's name in the
// middle, the chosen one on a grey; a click shows a tab (a middle click closes it), the
// cross at a tab's left (while the pointer is over it) closes it, and + at the end adds
// one. Its figures are in Look; the room between moves the window.
Item {
    id: tabBar

    required property FileBrowser host
    Accessible.role: Accessible.PageTabList
    Accessible.name: qsTr("Folder Tabs")
    property bool windowActive: Tokens.alwaysActive || Window.active
    readonly property int count: host.tabs.length
    readonly property real tabWidth: Math.max(0, (width - 2 * Look.tabInset - Look.tabAddWidth - count * Look.tabSpacing) / Math.max(1, count))

    height: Look.tabBarHeight

    Rectangle {
        anchors.fill: parent
        color: Tokens.colors.windowBackground
    }
    WindowMover {
        anchors.fill: parent
    }

    Repeater {
        model: tabBar.count

        Item {
            id: tab

            required property int index
            readonly property bool chosen: index === tabBar.host.currentTab
            readonly property var kept: tabBar.host.tabs[index] || ({})

            x: Look.tabInset + index * (tabBar.tabWidth + Look.tabSpacing)
            y: Look.tabTop
            width: tabBar.tabWidth
            height: Look.tabHeight

            Rectangle {
                anchors.fill: parent
                radius: Look.tabRadius
                color: Look.ink(tab.chosen ? (tabBar.windowActive ? Look.tabFill : Look.tabFillInactive)
                                           : choose.hovered ? Look.tabHoverFill : 0)
            }
            ActionArea {
                id: choose
                label: caption.text
                Accessible.role: Accessible.PageTab
                Accessible.selected: tab.chosen
                hoverEnabled: true
                onClicked: tabBar.host.selectTab(tab.index)
                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: tabBar.host.closeTab(tab.index)
                }
            }
            Text {
                id: caption
                Accessible.ignored: true
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - 2 * (Look.tabCloseSize + 6))
                elide: Text.ElideMiddle
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: tab.chosen ? tabBar.host.title : (tab.kept.title || FileOps.fileName(tab.kept.url || ""))
                font.pixelSize: WindowMetrics.body
                font.weight: Tokens.textWeight(13, Font.DemiBold)
                font.letterSpacing: Tokens.textSpacing(13)
                color: tab.chosen && tabBar.windowActive ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
            }
            // Close, at the tab's left while the pointer is over it.
            ActionArea {
                id: closer
                anchors.fill: undefined
                label: qsTr("Close %1").arg(caption.text)
                visible: choose.hovered || hovered || activeFocus || choose.activeFocus || tab.chosen
                x: 3
                anchors.verticalCenter: parent.verticalCenter
                width: Look.tabCloseSize
                height: Look.tabCloseSize
                hoverEnabled: true
                onClicked: tabBar.host.closeTab(tab.index)
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Look.ink(closer.pressed ? 0.16 : closer.hovered ? 0.08 : 0)
                }
                Glyph {
                    anchors.centerIn: parent
                    width: 8
                    height: 8
                    name: "close"
                    size: 8
                    weight: Font.DemiBold
                    color: Tokens.colors.labelsSecondary
                }
            }
        }
    }

    // + : a new tab.
    ActionArea {
        id: add
        anchors.fill: undefined
        label: qsTr("New Tab")
        x: tabBar.width - Look.tabInset - Look.tabAddWidth
        y: Look.tabTop
        width: Look.tabAddWidth
        height: Look.tabHeight
        hoverEnabled: true
        onClicked: tabBar.host.newTab("")
        Rectangle {
            anchors.fill: parent
            radius: Look.tabRadius
            color: Look.ink(add.pressed ? Look.tabFill : add.hovered ? Look.tabHoverFill : 0)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 11
            height: 1.5
            radius: 0.75
            color: Tokens.colors.labelsSecondary
        }
        Rectangle {
            anchors.centerIn: parent
            width: 1.5
            height: 11
            radius: 0.75
            color: Tokens.colors.labelsSecondary
        }
    }

    // The hairline under it, from the sidebar's glass to the window's edge.
    Rectangle {
        x: -Look.contentGap
        y: tabBar.height - 1
        width: tabBar.width + Look.contentGap
        height: 1
        color: Look.ink(Look.tabRuleInk)
    }
}

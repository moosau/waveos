pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import WaveOS.Design
import WaveOSFiles

Item {
    id: frame
    required property FileBrowser browser
    required property FilesPreferences preferences
    required property FolderModel directory
    function focusSearch() { toolbar.focusSearch(); }
    readonly property Item currentView: viewLoader.item
    anchors.fill: parent

    readonly property real fittedSidebar: WindowMetrics.sidebarWidth(frame.preferences.sidebarWidth, width, Look.windowMinimumWidth - Look.sidebarMinimumWidth)
    readonly property real glassRight: frame.browser.sidebarShown ? fittedSidebar - WindowMetrics.sidebarMargin : 0
    readonly property real contentX: frame.browser.sidebarShown ? glassRight + Look.contentGap : 0
    readonly property real bottomBars: (frame.preferences.showPathBar ? Look.pathBarHeight : 0) + (frame.preferences.showStatusBar ? Look.statusBarHeight : 0)
    readonly property real tabBarHeight: frame.browser.tabBarShown ? Look.tabBarHeight : 0

    WindowFrame {
        anchors.fill: parent

        WindowBackground {
            anchors.fill: parent
            color: Tokens.colors.textBackground
            sidebar: sidebar
        }

        // The folder, in the view chosen; under the tab bar, when there is one, as if the
        // toolbar were that much taller.
        Item {
            id: viewArea
            x: frame.contentX
            y: frame.tabBarHeight
            width: parent.width - x
            height: parent.height - frame.bottomBars - y

            Loader {
                id: viewLoader
                anchors.fill: parent
                focus: true
                sourceComponent: frame.browser.viewMode === 1 ? listComponent : frame.browser.viewMode === 2 ? columnComponent : frame.browser.viewMode === 3 ? galleryComponent : iconComponent
                onLoaded: item.forceActiveFocus()
            }

            // What could not be listed, and an empty folder's quiet.
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: Look.toolbarHeight / 2
                width: parent.width - 80
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: frame.browser.viewMode !== 2 && (frame.directory.errorText !== "" || (!frame.directory.loading && frame.directory.count === 0 && (frame.browser.searching || frame.directory.isTrash)))
                text: frame.directory.errorText !== "" ? frame.directory.errorText
                      : frame.browser.searching ? "No Results" : "Trash is empty"
                color: Tokens.colors.labelsTertiary
                font.pixelSize: frame.directory.errorText !== "" ? WindowMetrics.body : 17
                font.weight: Font.DemiBold
            }

            // The trash's own bar, as Files shows it.
            Rectangle {
                visible: frame.directory.isTrash && frame.browser.viewMode !== 2
                y: Look.toolbarHeight
                width: parent.width
                height: 34
                color: Tokens.colors.textBackground
                Text {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Trash"
                    font.pixelSize: WindowMetrics.body
                    font.weight: Font.DemiBold
                    color: Tokens.colors.labelsPrimary
                }
                PushButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Empty"
                    controlSize: Design.Small
                    enabled: !FileOps.trashEmpty
                    onClicked: frame.browser.emptyTrash()
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.colors.labelsQuinary
                }
            }
        }

        Component {
            id: iconComponent
            IconView {
                folder: frame.directory
                host: frame.browser
                topInset: frame.directory.isTrash ? 34 : 0
            }
        }
        Component {
            id: listComponent
            ListMode {
                folder: frame.directory
                host: frame.browser
                topInset: frame.directory.isTrash ? 34 : 0
            }
        }
        Component {
            id: columnComponent
            ColumnMode {
                folder: frame.directory
                host: frame.browser
            }
        }
        Component {
            id: galleryComponent
            GalleryMode {
                folder: frame.directory
                host: frame.browser
                topInset: frame.directory.isTrash ? 34 : 0
            }
        }

        // The bars along the bottom, when asked for in the View menu.
        Column {
            x: frame.contentX
            y: parent.height - frame.bottomBars
            width: parent.width - x

            PathBar {
                width: parent.width
                visible: frame.preferences.showPathBar
                location: frame.browser.currentUrl
                onNavigate: url => frame.browser.go(url)
            }
            StatusBar {
                browser: frame.browser
                width: parent.width
                visible: frame.preferences.showStatusBar
                folder: frame.browser.activeModel
                freeSpace: frame.directory.freeSpace
            }
        }

        // WaveOS's scroll edge: what scrolls under the toolbar fades into the window.
        Rectangle {
            x: frame.contentX
            y: frame.tabBarHeight
            width: parent.width - x
            height: Look.toolbarHeight + Look.edgeFade * 0.25
            gradient: Gradient {
                GradientStop { position: 0; color: Tokens.colors.textBackground }
                GradientStop { position: 0.62; color: Qt.rgba(Tokens.colors.textBackground.r, Tokens.colors.textBackground.g, Tokens.colors.textBackground.b, 0.86) }
                GradientStop { position: 1; color: Qt.rgba(Tokens.colors.textBackground.r, Tokens.colors.textBackground.g, Tokens.colors.textBackground.b, 0) }
            }
        }

        // The tabs, under the toolbar and over the folder.
        FilesTabBar {
            visible: frame.browser.tabBarShown
            host: frame.browser
            x: frame.contentX
            y: Look.toolbarHeight
            width: parent.width - x
        }

        FilesToolbar {
            id: toolbar
            host: frame.browser
            x: frame.contentX
            width: parent.width - x
            navX: frame.browser.sidebarShown ? Look.navGap - Look.contentGap : WindowMetrics.afterControls + WindowMetrics.actionSize + WindowMetrics.gap - frame.contentX
        }

        Sidebar {
            id: sidebar
            visible: frame.browser.sidebarShown
            width: frame.fittedSidebar
            height: parent.height
            location: frame.browser.currentUrl
            onNavigate: url => frame.browser.go(url)
        }

        // The traffic lights: on the sidebar, or at the toolbar's start without it.
        WindowControls {
            x: Look.controlsX
            y: Look.controlsCentre - height / 2
        }

        SidebarToggle {
            x: frame.browser.sidebarShown ? WindowMetrics.togglePosition(frame.glassRight, width) : WindowMetrics.afterControls
            y: Look.controlsCentre - height / 2
            style: frame.browser.sidebarShown ? GlassButton.Flat : GlassButton.Glass
            shown: frame.browser.sidebarShown
            onToggleRequested: frame.preferences.showSidebar = !frame.preferences.showSidebar
        }

        SidebarResizeHandle {
            visible: frame.browser.sidebarShown
            edge: frame.glassRight
            y: Look.toolbarHeight
            currentWidth: frame.fittedSidebar
            minimum: Look.sidebarMinimumWidth
            maximum: Look.sidebarMaximumWidth
            onResizeRequested: value => frame.preferences.sidebarWidth = value
        }
    }
}

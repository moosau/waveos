import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// One pane of settings: its groups one under another, in the margins of the design
// system's form, under the window's toolbar (which shows `title`, and `subtitle` under it),
// scrolling when they are taller than the window.
Item {
    id: pane

    required property string title
    // A line under the pane's name in the toolbar, as Battery's level is.
    property string subtitle: ""
    // The pane opens with a PaneHero box: the toolbar shows no name until it has scrolled
    // up out of sight, as General's does.
    property bool hero: false
    readonly property bool titleShown: !hero || scroller.contentY > Look.heroHeight - Look.heroIconTop
    default property alias groups: column.data

    readonly property var form: Tokens.formLooks

    // Asks the window to show another pane, by its title: a row of General's list, Night
    // Shift from Displays.
    signal openPane(string title)

    Flickable {
        id: scroller
        anchors {
            fill: parent
            topMargin: Tokens.windowLooks.toolbar.height
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: column.implicitHeight
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: column
            x: pane.form.contentPadding[3]
            width: scroller.width - pane.form.contentPadding[3] - pane.form.contentPadding[1]
            topPadding: Look.paneTop
            bottomPadding: pane.form.contentPadding[2]
            spacing: pane.form.sectionSpacing
        }
    }

    // What has scrolled up under the toolbar fades away into it, not cut off by a line.
    Rectangle {
        anchors {
            top: scroller.top
            left: parent.left
            right: parent.right
        }
        height: 14
        opacity: scroller.contentY > 0 ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Look.background }
            GradientStop { position: 1; color: Qt.rgba(Look.background.r, Look.background.g, Look.background.b, 0) }
        }
    }
}

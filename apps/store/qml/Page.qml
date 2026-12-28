import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSStore

// A page of the Store: its name large at the top, what it shows under it, all of it
// scrolling under the top of the window (where the window draws its scroll edge). The page
// is set in from the sidebar's glass and the window's right edge by the Store's margin;
// its body starts at the name's baseline, and lays itself out from there.
Flickable {
    id: page

    // The window: what the page asks of it (opening an app, a list, going back).
    required property var host
    property string title
    property bool titled: true
    // What the page shows has come: it shows (Look.fadeIn).
    property bool loaded: true
    default property alias body: column.data
    readonly property real bodyWidth: width - 2 * Look.pageMargin

    clip: true
    contentWidth: width
    contentHeight: Math.max(height, column.y + column.implicitHeight + Look.pageBottom)
    boundsBehavior: Flickable.StopAtBounds
    T.ScrollBar.vertical: ScrollBar {}

    Text {
        x: Look.pageMargin + Look.textInset
        y: Look.titleBaseline - baselineOffset
        width: page.bodyWidth - 2 * Look.textInset
        visible: page.titled
        text: page.title
        elide: Text.ElideRight
        color: Tokens.colors.labelsPrimary
        font: Look.titleFont
    }

    Column {
        id: column
        x: Look.pageMargin
        y: page.titled ? Look.titleBaseline : 0
        width: page.bodyWidth
        opacity: page.loaded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.control } }
    }
}

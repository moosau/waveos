import QtCore
import WaveOSPreview
import "markup.js" as Markup

Settings {
    category: "Window"
    property int windowWidth: Look.windowWidth
    property int windowHeight: Look.windowHeight
    property real sidebarWidth: Look.sidebarWidth
    property bool showSidebar: true
    property string sidebarMode: "thumbnails"
    property int displayMode: 0
    // Every file's bookmarks: its URL to the pages, as JSON.
    property string bookmarks: "{}"

    // The markup toolbar, and the styles last chosen, as Preview keeps them.
    property bool markupShown: false
    property string highlightKind: "highlight"
    property string highlightColour: Markup.highlightColours[0].value
    property string strokeColour: "#ff3b30"
    property string fillColour: ""
    property real strokeWidth: 2
    property real textSize: 14
    property string textColour: "#000000"
    // The signatures made with Create Signature: [{ aspect, strokes }], as JSON.
    property string signatures: "[]"
}

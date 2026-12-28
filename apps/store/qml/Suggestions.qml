pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSStore

// What the Store offers under its search field while it is typed in: what was typed,
// and the names of apps that begin with it, each with the magnifying glass, on a menu
// reaching past the sidebar's edge. Up and Down move through them, Return searches
// for the one marked (or what was typed), a click searches for the one clicked.
Item {
    id: menu

    required property var field
    property var items: []
    property int marked: -1
    // Shut by a search, Escape or a click away, until the words change again.
    property bool shut: false

    signal picked(string text)

    visible: field.activeFocus && !shut && field.text.trim() !== "" && items.length > 0
    height: list.height + 2 * Look.suggestionsPadding

    Connections {
        target: menu.field
        function onTextChanged() {
            menu.shut = false;
            menu.marked = -1;
            menu.items = store.suggestions(menu.field.text);
        }
    }

    function move(by) {
        if (!visible)
            return false;
        marked = Math.max(-1, Math.min(items.length - 1, marked + by));
        return true;
    }
    function choose() {
        const text = marked >= 0 ? items[marked] : field.text.trim();
        shut = true;
        if (text !== "")
            picked(text);
    }

    // A menu's pale grey over the window, with its edge and shadow (glass would show the
    // sidebar's rows through it: the window manager blurs only what is behind the window).
    RectangularShadow {
        anchors.fill: parent
        radius: Look.suggestionsRadius
        blur: 16
        offset.y: 4
        color: Qt.rgba(0, 0, 0, 0.18)
    }
    Rectangle {
        anchors.fill: parent
        radius: Look.suggestionsRadius
        color: Tokens.dark ? Look.suggestionsDark : Look.suggestionsLight
        border.width: 1
        border.color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1)
    }

    Column {
        id: list
        y: Look.suggestionsPadding
        width: parent.width

        Repeater {
            model: menu.items

            Item {
                id: item
                required property string modelData
                required property int index
                width: list.width
                height: Look.suggestionHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    radius: 5
                    visible: menu.marked === item.index
                    color: Tokens.colors.accent
                }
                Glyph {
                    x: Look.suggestionGlyphX
                    anchors.verticalCenter: parent.verticalCenter
                    name: "magnifier"
                    size: 12
                    color: menu.marked === item.index ? "white" : Tokens.colors.labelsSecondary
                }
                Text {
                    x: Look.suggestionTextX
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 10
                    elide: Text.ElideRight
                    text: item.modelData
                    color: menu.marked === item.index ? "white" : Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: menu.marked = item.index
                    onClicked: {
                        menu.marked = item.index;
                        menu.choose();
                    }
                }
            }
        }
    }
}

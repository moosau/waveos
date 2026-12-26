pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSStore

// The Store's sidebar: the design system's sidebar (its Liquid Wave inside the window's
// edge), with the search field at the top, the pages under it (Discover to Updates, Updates
// with its count), and at the foot the account signed in to the computer. The traffic lights are the window's, laid over the glass's top.
SidebarPanel {
    id: sidebar

    // The page chosen in the list ("" while search results show).
    property string current: "discover"
    property int updateCount: 0
    // The suggestions under the search field (the window's): the keys move through them.
    property var menu: null
    // The search field, for the window's suggestions and its keys.
    readonly property alias field: search

    signal pageChosen(string id)
    signal searched(string text)

    showsControls: false

    readonly property real glassTop: look.margin + look.padding[0]

    // Return in the search field: the suggestion marked, or what was typed.
    function submit() {
        if (menu)
            menu.choose();
        else if (search.text.trim() !== "")
            searched(search.text.trim());
    }

    Item {
        id: body
        width: parent.width
        height: sidebar.height - 2 * sidebar.look.margin - sidebar.look.padding[0] - sidebar.look.padding[2]

        // The room above the search field moves the window.
        WindowMover {
            width: parent.width
            height: search.y
        }

        SearchField {
            id: search
            x: Look.searchInset
            y: Look.searchTop - sidebar.glassTop
            width: parent.width - 2 * Look.searchInset
            height: Look.searchHeight
            controlSize: Look.searchSize
            leftPadding: Look.searchTextX
            Keys.onDownPressed: (event) => { event.accepted = sidebar.menu ? sidebar.menu.move(1) : false; }
            Keys.onUpPressed: (event) => { event.accepted = sidebar.menu ? sidebar.menu.move(-1) : false; }
            Keys.onReturnPressed: sidebar.submit()
            Keys.onEnterPressed: sidebar.submit()
            // As the App Store: Escape empties the field first (the suggestions stay, ready
            // to type again); a second Escape on an empty field leaves it.
            Keys.onEscapePressed: {
                if (search.text.length > 0) {
                    search.clear();
                } else {
                    search.focus = false;
                }
            }

            // As the Store's: round ends, no border, the kit's secondary fill, the
            // accent's ring round it while it is typed in.
            background: Item {
                SquircleRect {
                    anchors.fill: parent
                    radius: height / 2
                    color: Tokens.colors.fillsOpaqueSecondary
                }
                FocusRing {
                    anchors.fill: parent
                    visible: search.activeFocus
                    radius: height / 2
                    color: Tokens.colors.accent
                }
                Glyph {
                    x: Look.searchGlyphCentre - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    name: "magnifier"
                    size: search.metrics.fieldsFontSizeSearchGlyph
                    color: Tokens.colors.labelsSecondary
                }
            }
        }

        Column {
            y: Look.rowsTop - sidebar.glassTop
            width: parent.width

            Repeater {
                model: Picks.pages

                // Rows taller than most sidebars', as the Store's are.
                SidebarItem {
                    required property var modelData
                    width: parent.width
                    implicitHeight: Look.rowHeight
                    faintSelection: true
                    leadCentre: Look.rowSymbolCentre
                    symbolSize: Look.rowSymbolSize
                    labelInset: Look.rowTextX
                    icon.source: Look.sym(modelData.symbol)
                    text: modelData.title
                    highlighted: sidebar.current === modelData.id
                    detail: modelData.id === "updates" && sidebar.updateCount > 0 ? String(sidebar.updateCount) : ""
                    detailBadge: true
                    rightPadding: Look.badgeEnd
                    onPicked: {
                        search.focus = false;
                        sidebar.pageChosen(modelData.id);
                    }
                }
            }
        }

        // The account signed in: its picture in a circle and its name.
        Item {
            id: account

            readonly property var user: accounts.current

            width: parent.width
            height: Look.accountPicture
            y: parent.height + sidebar.look.padding[2] - Look.accountCentre - height / 2

            Item {
                id: picture
                x: Look.accountInset
                width: Look.accountPicture
                height: Look.accountPicture

                Image {
                    id: face
                    anchors.fill: parent
                    visible: false
                    source: account.user.icon ? encodeURI("file://" + account.user.icon) : ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                }
                Rectangle {
                    id: round
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: parent
                    visible: face.status === Image.Ready
                    source: face
                    maskEnabled: true
                    maskSource: round
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                // No picture: the person symbol, as WaveOS draws an account without one.
                SymbolIcon {
                    anchors.centerIn: parent
                    // Its circle is five sixths of its square: as wide as a picture's.
                    size: Look.accountPicture * 1.2
                    visible: face.status !== Image.Ready
                    source: Look.sym("store-account")
                    color: Tokens.colors.labelsSecondary
                }
            }
            Text {
                x: Look.accountTextX
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 12
                elide: Text.ElideRight
                text: account.user.fullName || account.user.name || ""
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Look.accountFontSize
                font.weight: Font.DemiBold
            }
        }
    }
}

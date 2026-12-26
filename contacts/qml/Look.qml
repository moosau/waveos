pragma Singleton
import QtQuick
import WaveOS.Design

// Contacts' own layout. Measured from the design: one card open. Every colour, font and control comes
// from the design system; the card's colour is the photo's.
QtObject {
    // 877 x 702 in the design.
    readonly property int windowWidth: 877
    readonly property int windowHeight: 702
    readonly property int windowMinimumWidth: 700
    readonly property int windowMinimumHeight: 480
    readonly property int resizeEdge: 6
    readonly property int controlsX: 18
    readonly property real controlsCentre: 26

    // ---- the sidebar -------------------------------------------------------------------

    // The glass ends 223 from the window's left; the sidebar button's middle 199 in, its
    // symbol 19.5 across. All Contacts on a pill from 18 to 213, 30 high, its middle 67
    // down, its name 24 in; an account's name 37 under it and its "All" 26 under that, the
    // next account 63 under the last. The name's place is from the glass's edge, 8 in from
    // the window's.
    readonly property int sidebarRight: 223
    readonly property real sidebarButtonCentre: 199
    readonly property real sidebarSymbol: 19.5
    readonly property int listTopInGlass: 34
    readonly property int rowHeight: 30
    readonly property real textX: 16
    readonly property int headerHeight: 33
    readonly property int headerFoot: 4

    // ---- the list ----------------------------------------------------------------------

    // From 10 after the sidebar's glass, 190 wide, 62 down; a card's row 52 high, the chosen
    // one filled with the accent with corners of 10; its photo 36 across with its middle 24
    // in; its name 50 in, 13-point semibold, its company (or "My Card") under it, 11-point,
    // the two lines 16 apart.
    readonly property int listX: 10
    readonly property int listWidth: 190
    readonly property real listTop: 62
    readonly property real contactRow: 52
    readonly property int listAvatar: 36
    readonly property real listAvatarCentre: 24
    readonly property real listTextX: 50

    // ---- the card ----------------------------------------------------------------------

    // From 11 after the list to 10 from the window's right, 52 down to 10 from its foot,
    // corners of 18. The photo 190 across, its top 17 under the card's; the name under it,
    // 40-point bold, its middle 269 under the card's top; the groups of fields 346 wide,
    // the first 321 under the card's top and 10 apart, corners of 20, a quarter darker than
    // the card; a field 53 high, its label over its value, both 13-point.
    readonly property int cardGap: 11
    readonly property int cardEnd: 10
    readonly property real cardTop: 52
    readonly property int cardRadius: 18
    readonly property int bigAvatar: 190
    readonly property int avatarTop: 17
    readonly property int nameSize: 40
    readonly property int groupWidth: 346
    readonly property int groupRadius: 20
    readonly property int fieldSize: 13
    readonly property int groupGap: 10
    readonly property int nameGap: 18

    // ---- the toolbar -------------------------------------------------------------------

    // Edit (a capsule of glass 40 wide) and New Contact (a circle 36 across) before the
    // search field (180 wide, 36 high), 16 apart, the last ending 8 from the window's right.
    readonly property int glassButton: 36
    readonly property int editWidth: 40
    readonly property int barGap: 16
    readonly property int barEnd: 8
    readonly property int searchWidth: 180

    // A card with no photo is grey, as Contacts draws it.
    readonly property color plainCard: Tokens.dark ? "#5b5b60" : "#a7a7ad"

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
    function hairline() {
        return Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1);
    }
}

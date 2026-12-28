pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFontBook

// The samples view: each family's name, small and grey, over a line of text drawn in its
// regular typeface at the slider's size (its own script's letters where it has no Latin
// ones), one under another, as Font Book's strips.
ListView {
    id: list

    required property var host

    clip: true
    topMargin: 14
    bottomMargin: 20
    boundsBehavior: Flickable.StopAtBounds
    model: host.shownFamilies
    T.ScrollBar.vertical: ScrollBar {}
    focus: true
    currentIndex: host.shownFamilies.findIndex(f => f.family === host.selectedFamily)
    onCurrentIndexChanged: if (currentIndex >= 0 && host.shownFamilies[currentIndex]) host.select(host.shownFamilies[currentIndex].family, 0)
    Keys.onReturnPressed: if (currentIndex >= 0) host.openFamily(host.shownFamilies[currentIndex].family)

    delegate: Item {
        id: strip
        required property var modelData
        required property int index
        readonly property bool chosen: list.host.selectedFamily === modelData.family
        width: list.width
        height: label.height + sample.height + 22

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            radius: 8
            color: strip.chosen ? Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, 0.14) : "transparent"
        }
        Text {
            id: label
            x: 22
            y: 8
            text: strip.modelData.family + "  ·  " + strip.modelData.count + (strip.modelData.count === 1 ? " style" : " styles")
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.caption
        }
        Text {
            id: sample
            x: 22
            y: label.y + label.height + 4
            width: strip.width - 44
            text: strip.modelData.sample === "Aa" ? Look.pangram : strip.modelData.sample.repeat(8)
            color: Tokens.colors.labelsPrimary
            font.family: strip.modelData.family
            font.styleName: strip.modelData.styles[0].style
            font.pixelSize: list.host.sampleSize
            elide: Text.ElideRight
        }
        Rectangle {
            x: 22
            width: strip.width - 44
            y: strip.height - 1
            height: 1
            color: Tokens.colors.fillsOpaqueTertiary
            opacity: 0.6
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                list.forceActiveFocus();
                list.host.select(strip.modelData.family, 0);
            }
            onDoubleTapped: list.host.openFamily(strip.modelData.family)
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: {
                list.host.select(strip.modelData.family, 0);
                familyMenu.family = strip.modelData;
                familyMenu.popup();
            }
        }
    }

    FamilyMenu {
        id: familyMenu
        host: list.host
    }
}

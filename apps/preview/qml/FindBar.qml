pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview

Rectangle {
    id: bar
    required property PreviewNavigation navigation
    required property PdfMatches matches
    height: Look.markupRowHeight
    color: Tokens.colors.textBackground
    clip: true
    Row {
        id: sorting
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: width + 20 <= actions.x
        spacing: 8
        Text {
            text: qsTr("Sort By")
            font: Tokens.caption1Regular
            color: Tokens.colors.labelsSecondary
            anchors.verticalCenter: parent.verticalCenter
        }
        SegmentedControl {
            model: [qsTr("Search Rank"), qsTr("Page Order")]
            controlSize: Design.Small
            currentIndex: bar.matches.ranked ? 0 : 1
            onActivated: index => bar.matches.ranked = index === 0
        }
    }
    Row {
        id: actions
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Text {
            Accessible.role: Accessible.StaticText
            Accessible.name: text
            Accessible.ignored: !visible
            visible: bar.width > width + previous.width + next.width + done.width + 48
            anchors.verticalCenter: parent.verticalCenter
            color: Tokens.colors.labelsSecondary
            font: Tokens.caption1Regular
            text: bar.matches.pages.length === 1 ? qsTr("Found on 1 page")
                  : qsTr("Found on %1 pages").arg(bar.matches.pages.length)
        }
        PushButton {
            id: previous
            glyph: "chevronLeft"
            controlSize: Design.Small
            Accessible.name: qsTr("Previous match")
            enabled: bar.matches.found > 0
            onClicked: bar.navigation.previousResult()
        }
        PushButton {
            id: next
            glyph: "chevronRight"
            controlSize: Design.Small
            Accessible.name: qsTr("Next match")
            enabled: bar.matches.found > 0
            onClicked: bar.navigation.nextResult()
        }
        PushButton {
            id: done
            text: qsTr("Done")
            controlSize: Design.Small
            onClicked: {
                bar.navigation.searchText = "";
                if (bar.navigation.pdfView)
                    bar.navigation.pdfView.forceActiveFocus();
            }
        }
    }
}

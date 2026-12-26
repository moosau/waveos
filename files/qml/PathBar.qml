pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// The path bar (View ▸ Show Path Bar): the folders from the disk down to the one shown,
// each with its icon, a chevron between them; clicking one goes there.
Rectangle {
    id: bar

    required property var host

    height: Look.pathBarHeight
    color: Tokens.colors.windowBackground

    Rectangle {
        width: parent.width
        height: 1
        color: Tokens.colors.labelsQuinary
    }

    Flickable {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        contentWidth: crumbs.width
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onContentWidthChanged: contentX = Math.max(0, contentWidth - width)

        Row {
            id: crumbs
            height: parent.height
            spacing: 4

            Repeater {
                model: bar.host.currentUrl ? FileOps.pathTo(bar.host.currentUrl) : []

                Row {
                    id: crumb
                    required property var modelData
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Glyph {
                        visible: crumb.index > 0
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronRight"
                        size: 9
                        weight: Font.Bold
                        color: Tokens.colors.labelsTertiary
                    }
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        source: Look.icon(crumb.modelData.icon)
                        sourceSize: Qt.size(32, 32)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: crumb.modelData.name
                        font.pixelSize: 11
                        color: Tokens.colors.labelsSecondary

                        TapHandler {
                            onTapped: bar.host.go(crumb.modelData.url)
                        }
                    }
                }
            }
        }
    }
}

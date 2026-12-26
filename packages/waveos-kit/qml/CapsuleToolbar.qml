import QtQuick

// Floating Liquid Glass capsule toolbar container (floating glass toolbar pills).
Item {
    id: root

    property Item backdropSource: null
    default property alias content: row.data

    implicitWidth: row.implicitWidth + KitTokens.space2 * 2
    implicitHeight: 38

    GlassSurface {
        anchors.fill: parent
        tier: "control"
        radius: KitTokens.radiusPill
        backdropSource: root.backdropSource
        shadowEnabled: true
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: KitTokens.space1
    }
}

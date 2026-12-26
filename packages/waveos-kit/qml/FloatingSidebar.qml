import QtQuick

// Concentric inset Liquid Glass sidebar (12px radius, 8px inset inside a 20px AppWindow).
Item {
    id: root

    property Item backdropSource: null
    property bool showTrafficLights: true
    property bool windowActive: true
    default property alias content: bodyColumn.data

    signal closeClicked()
    signal minimizeClicked()
    signal zoomClicked()

    implicitWidth: 224

    GlassSurface {
        id: glass
        anchors.fill: parent
        tier: "sidebar"
        radius: KitTokens.radiusSidebar
        backdropSource: root.backdropSource
        shadowEnabled: false
    }

    Column {
        anchors.fill: parent
        anchors.margins: KitTokens.space3
        spacing: KitTokens.space3

        Item {
            visible: root.showTrafficLights
            width: parent.width
            height: 22

            TrafficLights {
                anchors.left: parent.left
                anchors.leftMargin: KitTokens.space1
                anchors.verticalCenter: parent.verticalCenter
                windowActive: root.windowActive
                onCloseClicked: root.closeClicked()
                onMinimizeClicked: root.minimizeClicked()
                onZoomClicked: root.zoomClicked()
            }
        }

        Column {
            id: bodyColumn
            width: parent.width
            spacing: KitTokens.space1
        }
    }
}

import QtQuick

// Crisp high-contrast grouped content card for Settings / Store / forms.
Rectangle {
    id: root

    default property alias content: innerColumn.data
    property int padding: KitTokens.space4

    width: parent ? parent.width : 320
    implicitHeight: innerColumn.implicitHeight + padding * 2
    radius: KitTokens.radiusCard
    color: KitTokens.bgContent
    border.width: 1
    border.color: KitTokens.borderHairline

    Column {
        id: innerColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.padding
        spacing: KitTokens.space3
    }
}

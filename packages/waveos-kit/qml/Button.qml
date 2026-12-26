import QtQuick
import QtQuick.Templates as T

// WaveOS Button supporting prominent | glass | secondary | destructive variants.
T.Button {
    id: control

    // "prominent" | "glass" | "secondary" | "destructive"
    property string variant: "secondary"
    property bool pill: variant === "glass"
    property Item backdropSource: null

    implicitWidth: Math.max(68, labelText.implicitWidth + KitTokens.space4 * 2)
    implicitHeight: pill ? 32 : 30

    scale: control.down ? 0.97 : 1.0
    Behavior on scale {
        NumberAnimation {
            duration: KitTokens.motionInstant
            easing.type: Easing.OutCubic
        }
    }

    background: Item {
        readonly property real btnRadius: control.pill ? KitTokens.radiusPill : KitTokens.radiusControl

        // Keyboard focus ring
        Rectangle {
            visible: control.visualFocus
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.btnRadius + 3
            color: "transparent"
            border.width: 3
            border.color: KitTokens.borderFocus
        }

        // Liquid Glass variant
        GlassSurface {
            visible: control.variant === "glass"
            anchors.fill: parent
            tier: "control"
            radius: parent.btnRadius
            backdropSource: control.backdropSource
            shadowEnabled: false
            customTint: control.down
                ? KitTokens.bgControlActive
                : (control.hovered ? KitTokens.bgControlHover : "transparent")
        }

        // Solid / semantic variants
        Rectangle {
            visible: control.variant !== "glass"
            anchors.fill: parent
            radius: parent.btnRadius
            color: {
                if (!control.enabled) return KitTokens.bgControl;
                if (control.variant === "prominent") {
                    return control.down ? Qt.darker(KitTokens.accentPrimary, 1.12)
                         : (control.hovered ? KitTokens.accentHover : KitTokens.accentPrimary);
                }
                if (control.variant === "destructive") {
                    return control.down ? Qt.darker(KitTokens.statusDanger, 1.12)
                         : (control.hovered ? Qt.lighter(KitTokens.statusDanger, 1.08) : KitTokens.statusDanger);
                }
                return control.down ? KitTokens.bgControlActive
                     : (control.hovered ? KitTokens.bgControlHover : KitTokens.bgControl);
            }
            border.width: control.variant === "secondary" ? 1 : 0
            border.color: KitTokens.borderHairline

            Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }
        }
    }

    contentItem: Text {
        id: labelText
        text: control.text
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeBody
        font.weight: control.variant === "prominent" ? Font.DemiBold : Font.Medium
        color: {
            if (!control.enabled) return KitTokens.textTertiary;
            if (control.variant === "prominent" || control.variant === "destructive") {
                return KitTokens.accentOnPrimary;
            }
            return KitTokens.textPrimary;
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}

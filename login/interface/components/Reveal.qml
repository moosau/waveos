import QtQuick
import QtQuick.Effects

// Brings its content in and out the way everything on this screen moves: a blur clearing
// as it fades and rises into place, and the same in reverse, faster, on the way out.
Item {
    id: reveal

    default property alias content: surface.data
    property bool shown: true
    // Held back on the way in, so a list can arrive one row after another.
    property int enterDelay: 0
    // 0 is gone, 1 is fully there.
    property real presence: 0

    implicitWidth: surface.childrenRect.width
    implicitHeight: surface.childrenRect.height
    enabled: shown

    states: State {
        name: "shown"
        when: reveal.shown
        PropertyChanges {
            reveal.presence: 1
        }
    }
    transitions: [
        Transition {
            to: "shown"
            enabled: Config.enableAnimations
            SequentialAnimation {
                PauseAnimation {
                    duration: reveal.enterDelay
                }
                NumberAnimation {
                    property: "presence"
                    duration: Config.motionEnter
                    easing.type: Easing.OutCubic
                }
            }
        },
        Transition {
            from: "shown"
            enabled: Config.enableAnimations
            NumberAnimation {
                property: "presence"
                duration: Config.motionExit
                easing.type: Easing.OutCubic
            }
        }
    ]

    Item {
        id: surface
        anchors.fill: parent
        opacity: reveal.presence
        transform: Translate {
            y: (1 - reveal.presence) * Config.motionRise * Config.generalScale
        }
        // Only while moving: at rest the content is drawn directly, as sharp as it gets.
        layer.enabled: reveal.presence > 0 && reveal.presence < 1
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: Config.motionBlur
            blur: 1 - reveal.presence
        }
    }
}

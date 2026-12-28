pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPreview
import "markup.js" as Markup

// Create Signature, as Preview's sheet has it with the trackpad chosen: a pale panel with a
// blue line to sign on, signed here with the pointer (dragging draws, each press a new
// stroke), then Clear, Cancel or Done. Done keeps the signature, its strokes as fractions
// of the box round them, for the Sign menu.
Sheet {
    id: sheet

    // Asked to keep a signature: { aspect, strokes }.
    signal signed(var signature)

    property var strokes: []
    property var stroke: []

    function reset() {
        strokes = [];
        stroke = [];
    }
    onAboutToShow: reset()

    Column {
        spacing: 14

        Text {
            text: "Create Signature"
            font.pixelSize: WindowMetrics.body
            font.weight: Font.DemiBold
            color: Tokens.colors.labelsPrimary
        }

        Rectangle {
            id: pad
            width: 400
            height: 220
            radius: 8
            gradient: Gradient {
                GradientStop { position: 0; color: Tokens.dark ? "#3a3a3c" : "#f2f2f2" }
                GradientStop { position: 1; color: Tokens.dark ? "#2c2c2e" : "#d9d9d9" }
            }
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.1)
            clip: true

            // The line to sign on.
            Rectangle {
                x: 16
                y: parent.height * 0.68
                width: parent.width - 32
                height: 1.5
                color: "#5b9bf0"
            }

            MarkupShape {
                id: ink
                anchors.fill: parent
                zoom: 1
                pad: 0
                annotation: ({
                    kind: "ink", x: 0, y: 0, w: pad.width, h: pad.height,
                    color: Tokens.dark ? "#ffffff" : "#000000", width: 2.2,
                    strokes: sheet.strokes.concat(sheet.stroke.length ? [sheet.stroke] : [])
                        .map(s => s.reduce((flat, p) => flat.concat([p.x / pad.width, p.y / pad.height]), []))
                })
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                preventStealing: true
                onPressed: (mouse) => sheet.stroke = [Qt.point(mouse.x, mouse.y)]
                onPositionChanged: (mouse) => {
                    if (pressed)
                        sheet.stroke = sheet.stroke.concat([Qt.point(mouse.x, mouse.y)]);
                }
                onReleased: {
                    sheet.strokes = sheet.strokes.concat([sheet.stroke]);
                    sheet.stroke = [];
                }
            }
        }

        Text {
            width: pad.width
            horizontalAlignment: Text.AlignHCenter
            text: "Sign your name on the line with the pointer."
            font.pixelSize: WindowMetrics.body
            color: Tokens.colors.labelsSecondary
        }

        Item {
            width: pad.width
            height: done.height

            PushButton {
                text: "Clear"
                enabled: sheet.strokes.length > 0
                onClicked: sheet.reset()
            }
            Row {
                anchors.right: parent.right
                spacing: 12
                PushButton {
                    text: "Cancel"
                    onClicked: sheet.close()
                }
                PushButton {
                    id: done
                    text: "Done"
                    style: PushButton.Preferred
                    enabled: sheet.strokes.length > 0
                    onClicked: {
                        const all = sheet.strokes.filter(s => s.length > 0);
                        const box = Markup.inkFrom(all, {});
                        sheet.signed({ aspect: box.w / box.h, strokes: box.strokes });
                        sheet.close();
                    }
                }
            }
        }
    }
}

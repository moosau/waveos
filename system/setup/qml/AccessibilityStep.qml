import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSetup

// Accessibility, offered before anything else is asked: the four kinds of feature, Vision,
// Motor, Hearing and Cognitive, side by side as tiles; one
// pressed opens a sheet of its features, each with its switch, which takes effect at once.
// Each is a setting the desktop already follows, the same as Settings > Accessibility's
// (Access, in src/Access.cpp); what is left on stays on after Setup.
Step {
    id: step

    icon: "qrc:/symbols/accessibility.svg"
    title: "Accessibility"
    subtitle: "Accessibility features adapt WaveOS to your needs. Turn them on now to help you finish setting up; you can change them at any time in Settings."

    // The kinds, and the features under each: [{name, symbol, about, features: [{key,
    // title, about}]}], the keys Access's.
    readonly property var kinds: [
        {
            name: "Vision", symbol: "vision",
            about: "Features to make what is on the screen easier to see, or to hear it read aloud.",
            features: [
                { key: "screenReader", title: "Screen reader", about: "Hear what is on the screen read aloud, with Orca." },
                { key: "zoom", title: "Zoom", about: "Hold Super and press = or - to zoom in and out." },
                { key: "largerText", title: "Larger text", about: "Make the text in windows, menus and title bars larger." },
                { key: "contrast", title: "Increase contrast", about: "Make the edges of controls and frames easier to see." },
                { key: "largerPointer", title: "Larger pointer", about: "Make the pointer bigger and easier to find." },
            ]
        },
        {
            name: "Motor", symbol: "motor",
            about: "Features for using the keyboard and the pointer in the way that suits you.",
            features: [
                { key: "stickyKeys", title: "Sticky Keys", about: "Press ⌃, ⌥, ⇧ or Super one at a time for a shortcut." },
                { key: "slowKeys", title: "Slow Keys", about: "A key counts only after it is held a moment." },
                { key: "bounceKeys", title: "Ignore repeated key presses", about: "A key pressed twice quickly counts once." },
                { key: "mouseKeys", title: "Mouse Keys", about: "Move the pointer with the number keys." },
            ]
        },
        {
            name: "Hearing", symbol: "hearing",
            about: "Features for when sound is hard to hear.",
            features: [
                { key: "flashScreen", title: "Flash the screen when an alert sound occurs", about: "The screen flashes when the system bell rings." },
            ]
        },
        {
            name: "Cognitive", symbol: "cognitive",
            about: "Features that make the screen calmer and easier to follow.",
            features: [
                { key: "reduceMotion", title: "Reduce motion", about: "Windows and menus appear without animating." },
                { key: "shakePointer", title: "Shake pointer to locate", about: "Move the pointer quickly back and forth to make it bigger for a moment." },
            ]
        },
    ]

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Look.accessTileSpacing

        Repeater {
            model: step.kinds

            // A kind: its symbol and its name in a tile.
            T.AbstractButton {
                id: tile
                required property var modelData

                width: Look.accessTileWidth
                height: Look.accessTileHeight
                focusPolicy: Qt.NoFocus
                onClicked: sheet.show(modelData)

                background: Rectangle {
                    radius: Look.accessTileRadius
                    color: Tokens.colors[tile.down ? "fillsOpaqueTertiary" : "fillsOpaqueQuaternary"]
                }
                contentItem: Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: Look.accessTileGap

                        SymbolIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            source: "qrc:/symbols/" + tile.modelData.symbol + ".svg"
                            size: Look.accessTileSymbol
                            color: Tokens.colors.accentLabel
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tile.modelData.name
                            color: Tokens.colors.labelsPrimary
                            font: Tokens.headlineRegular
                        }
                    }
                }
            }
        }
    }

    // A kind's features: the kit's sheet, its name and what it is for at the top, a form
    // of switches, and Done.
    Sheet {
        id: sheet

        property var kind: null

        function show(kind) {
            sheet.kind = kind;
            open();
        }

        parent: T.Overlay.overlay
        width: Look.accessSheetWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                width: parent.width
                text: sheet.kind ? sheet.kind.name : ""
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Text {
                width: parent.width
                text: sheet.kind ? sheet.kind.about : ""
                color: Tokens.colors.labelsSecondary
                font: Tokens.bodyRegular
                wrapMode: Text.WordWrap
            }
            FormSection {
                width: parent.width

                Repeater {
                    model: sheet.kind ? sheet.kind.features : []

                    FormRow {
                        required property var modelData
                        title: modelData.title
                        subtitle: modelData.about
                        subtitleWraps: true

                        Switch {
                            checked: access.revision >= 0 && access.isOn(modelData.key)
                            windowActive: true
                            onToggled: access.setOn(modelData.key, checked)
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                width: Math.max(Look.continueMinWidth / 2, implicitWidth)
                style: PushButton.Preferred
                text: "Done"
                windowActive: true
                onClicked: sheet.close()
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFontBook

// Font Validation, as Font Book shows it: each font checked, with a tick when nothing is
// wrong, a warning sign for what it can be used despite, and a cross for what keeps it from
// being installed; under each, what was found. Opened while adding fonts, the ones that
// passed can be installed from here.
Sheet {
    id: sheet

    required property var host
    property var results: []
    // Fonts waiting to be installed once the results are read.
    property var pending: []

    function show(list) {
        results = list;
        open();
    }

    width: 460
    onClosed: pending = []

    Column {
        width: parent.width
        spacing: 12

        Text {
            text: "Font Validation"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Tokens.title3Regular.pixelSize
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: {
                const bad = sheet.results.filter(r => r.problems.length > 0).length;
                const warned = sheet.results.filter(r => r.problems.length === 0 && r.warnings.length > 0).length;
                if (bad > 0)
                    return bad + (bad === 1 ? " font has" : " fonts have") + " serious problems and can’t be installed.";
                if (warned > 0)
                    return warned + (warned === 1 ? " font has" : " fonts have") + " minor problems.";
                return "No problems were found.";
            }
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }

        Rectangle {
            width: parent.width
            height: Math.min(260, list.contentHeight + 12)
            radius: 8
            color: Tokens.colors.textBackground
            border.width: 1
            border.color: Tokens.colors.fillsOpaqueTertiary
            ListView {
                id: list
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                model: sheet.results
                spacing: 8
                delegate: Row {
                    id: result
                    required property var modelData
                    width: list.width
                    spacing: 8
                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        color: result.modelData.problems.length > 0 ? Tokens.colors.accentsRed : result.modelData.warnings.length > 0 ? Tokens.colors.accentsYellow : Tokens.colors.accentsGreen
                        Text {
                            anchors.centerIn: parent
                            text: result.modelData.problems.length > 0 ? "✕" : result.modelData.warnings.length > 0 ? "!" : "✓"
                            color: "white"
                            font.pixelSize: WindowMetrics.caption
                            font.weight: Font.Bold
                        }
                    }
                    Column {
                        width: result.width - 26
                        Text {
                            width: parent.width
                            text: result.modelData.name
                            color: Tokens.colors.labelsPrimary
                            font.pixelSize: WindowMetrics.body
                            font.weight: Font.DemiBold
                            elide: Text.ElideMiddle
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: result.modelData.problems.concat(result.modelData.warnings).join("\n")
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            spacing: 10
            PushButton {
                visible: sheet.pending.length > 0
                text: "Cancel"
                onClicked: sheet.close()
            }
            PushButton {
                text: sheet.pending.length > 0 ? "Install Checked" : "Done"
                style: PushButton.Preferred
                onClicked: {
                    if (sheet.pending.length > 0)
                        FontLibrary.install(sheet.pending);
                    sheet.close();
                }
            }
        }
    }
}

import QtQuick
import WaveOS.Design
import WaveOSSettings

// Printers & Scanners: the printers set up, the default one, adding one found on the
// network with no driver to choose, and the scanners connected.
Pane {
    id: pane
    title: "Printers & Scanners"

    Component.onCompleted: {
        printers.refresh();
        printers.findScanners();
    }

    // The defaults, in a box of their own, as WaveOS opens the pane.
    Group {
        Setting {
            title: "Default printer"
            enabled: printers.printers.length > 0
            Picker {
                choices: printers.printers.length > 0
                    ? printers.printers.map(p => ({ name: p.info, value: p.name }))
                    : [{ name: "None", value: "" }]
                value: (printers.printers.find(p => p.isDefault) || { name: "" }).name
                onChosen: value => { if (value) printers.makeDefault(value); }
            }
        }
        Setting {
            title: "Default paper size"
            Picker {
                choices: [
                    { name: "A4", value: "a4" },
                    { name: "A5", value: "a5" },
                    { name: "US Letter", value: "letter" },
                    { name: "US Legal", value: "legal" },
                ]
                value: printers.paperSize
                onChosen: value => printers.paperSize = value
            }
        }
    }

    // The printers and scanners set up, or "No Printers" in the middle of the box.
    Group {
        Repeater {
            model: printers.printers

            Setting {
                id: printer
                required property var modelData
                title: modelData.info
                iconSource: "qrc:/symbols/pane-printers.svg"
                iconColorName: "graysGray"
                subtitle: (modelData.isDefault ? "Default · " : "") + modelData.state + (modelData.model ? " · " + modelData.model : "")

                PushButton {
                    enabled: !printers.busy
                    text: "Remove"
                    onClicked: printers.remove(printer.modelData.name)
                }
            }
        }
        Repeater {
            model: printers.scanners

            Setting {
                required property var modelData
                title: modelData.name
                subtitle: "Scanner"
                iconSource: "image://icon/scanner-symbolic"
                iconColorName: "graysGray"
            }
        }
        Item {
            visible: printers.printers.length === 0 && printers.scanners.length === 0
            width: parent.width
            height: Look.rowHeightIcon
            Text {
                anchors.centerIn: parent
                text: printers.busy ? "Setting up the printer…"
                      : printers.scanning ? "Looking for scanners…" : "No Printers"
                color: Tokens.colors.labelsSecondary
                font: Tokens.subheadlineRegular
            }
        }
    }
    Note {
        visible: printers.problem.length > 0
        color: Tokens.colors.accentsRed
        text: printers.problem
    }

    Footer {
        help: "Printers on your network that support driverless printing (IPP Everywhere) are set up without a driver: choose one from Add Printer, Scanner, or Fax…. The default printer is the one apps print to unless you choose another, and the default paper size the paper they set out on."

        PushButton {
            enabled: !printers.busy
            text: "Add Printer, Scanner, or Fax…"
            onClicked: {
                printers.search();
                printerChooser.open();
            }
        }
    }
    Chooser {
        id: printerChooser
        title: "Add Printer"
        hint: "Search printers"
        emptyText: printers.searching ? "Looking for printers on the network…" : "No printers found on the network."
        items: printers.nearby.map(found => ({ name: found.name, detail: "On this network · No driver needed", icon: "printer-symbolic", value: found }))
        onChosen: value => printers.add(value.uri, value.name)
    }
}

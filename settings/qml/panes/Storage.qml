import QtQuick
import WaveOS.Design
import WaveOSSettings

// Storage, as WaveOS has it: how much of the disk is used, as a bar coloured by what
// fills it with its key under it, then each kind with how much it takes. The sizes are du's,
// measured as the pane opens (Machine::measure); what is used besides is the system's.
// Sizes are written as WaveOS writes them, in thousands (GB, MB).
Pane {
    id: pane
    title: "Storage"

    Component.onCompleted: machine.measure()

    // Each kind's colour in the bar, as WaveOS colours its own.
    readonly property var colours: ({
        "Applications": Tokens.colors.accentsRed,
        "Documents": Tokens.colors.accentsOrange,
        "Desktop": Tokens.colors.accentsYellow,
        "Downloads": Tokens.colors.accentsGreen,
        "Pictures": Tokens.colors.accentsPink,
        "Music": Tokens.colors.accentsPurple,
        "Videos": Tokens.colors.accentsIndigo,
        "Trash": Tokens.colors.accentsBrown,
        "System Data": Tokens.colors.graysGray
    })

    function size(bytes) {
        if (bytes >= 1e9)
            return (bytes / 1e9).toFixed(2) + " GB";
        if (bytes >= 1e6)
            return (bytes / 1e6).toFixed(1) + " MB";
        if (bytes >= 1e3)
            return Math.round(bytes / 1e3) + " KB";
        return bytes + " bytes";
    }

    Group {
        Item {
            width: parent.width
            height: disk.height + 2 * Look.rowControlPadding

            Column {
                id: disk
                y: Look.rowControlPadding
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: used.height
                    Text {
                        text: "Disk"
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.bodyEmphasized
                    }
                    Text {
                        id: used
                        anchors.right: parent.right
                        text: pane.size(machine.diskTotal - machine.diskFree) + " of " + pane.size(machine.diskTotal) + " used"
                        color: Tokens.colors.labelsSecondary
                        font: Tokens.bodyRegular
                    }
                }
                // The bar: each kind its share of the disk, the free part bare.
                Rectangle {
                    width: parent.width
                    height: Look.storageBarHeight
                    radius: 4
                    clip: true
                    color: Tokens.colors.fillsOpaqueSecondary

                    Row {
                        height: parent.height
                        Repeater {
                            model: machine.storage
                            Rectangle {
                                required property var modelData
                                height: parent.height
                                width: machine.diskTotal > 0 ? Math.max(1, Math.round(parent.parent.width * modelData.bytes / machine.diskTotal)) : 0
                                color: pane.colours[modelData.name] || Tokens.colors.graysGray
                            }
                        }
                    }
                }
                // Its key: a dot of each kind's colour beside its name.
                Flow {
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: machine.storage
                        Row {
                            required property var modelData
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8
                                height: 8
                                radius: 4
                                color: pane.colours[modelData.name] || Tokens.colors.graysGray
                            }
                            Text {
                                text: modelData.name
                                color: Tokens.colors.labelsSecondary
                                font: Tokens.subheadlineRegular
                            }
                        }
                    }
                }
                Text {
                    visible: machine.measuring
                    text: "Calculating…"
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.subheadlineRegular
                }
            }
        }
    }

    Group {
        visible: machine.storage.length > 0
        Repeater {
            model: machine.storage
            Setting {
                required property var modelData
                title: modelData.name
                value: pane.size(modelData.bytes)
            }
        }
    }

    Footer {
        help: "The bar shows how much of the disk each kind of item takes. System Data is everything the system and its apps keep that is not in your folders. Empty the Trash in Files to free its space."
    }
}

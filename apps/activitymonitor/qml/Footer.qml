pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSActivityMonitor

// The foot of the window: the figures of the tab shown for the whole computer, in a box in
// the middle with corners of 4 and three parts, as Activity Monitor's. CPU: System, User
// and Idle, the CPU Load graph, Threads and Processes. Memory: the Memory Pressure graph,
// Physical Memory to Swap Used, and App, Wired and Compressed memory. Energy: the Energy
// Impact graph, and the battery's charge and time where there is a battery. Disk and
// Network: the counts of reads and writes (packets), the graph (its title a menu that
// shows the counts or the bytes), and the bytes.
Item {
    id: footer

    property int tab: 0
    readonly property var s: monitor.stats
    readonly property var h: monitor.history
    readonly property color rule: Tokens.dark ? Look.footerLineDark : Look.footerLineLight
    // The Disk and Network graphs show the counts (IO, Packets) or the bytes (Data).
    property bool diskData: false
    property bool networkData: false
    // The parts' widths: the measured 184, 172 and 184, wider where the labels are longer
    // (Memory's middle, Disk's and Network's sides).
    readonly property real side: tab === 3 || tab === 4 ? Look.sideWidth + 22 : Look.sideWidth
    readonly property real middle: tab === 1 ? Look.boxWidth - 2 * Look.sideWidth + 44 : Look.boxWidth - 2 * Look.sideWidth

    function bytes(v) { return monitor.formatBytes(v || 0, false); }
    function memory(v) { return monitor.formatBytes(v || 0, true); }
    function count(v) { return monitor.formatCount(v || 0); }
    function percent(v) { return Number(v || 0).toFixed(2) + "%"; }
    function hours(v) {
        if (v === undefined || v < 0) {
            return "—";
        }
        const minutes = Math.round(v * 60);
        return Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0");
    }

    readonly property var figures: {
        switch (tab) {
        case 0: return {
            left: [{ label: "System:", value: percent(s.cpuSystem), color: Look.systemColor },
                   { label: "User:", value: percent(s.cpuUser), color: Look.userColor },
                   { label: "Idle:", value: percent(s.cpuIdle) }],
            right: [{ label: "Threads:", value: count(s.threads) }, { label: "Processes:", value: count(s.processes) }] };
        case 1: return {
            left: [{ label: "Physical Memory:", value: memory(s.physicalMemory) },
                   { label: "Memory Used:", value: memory(s.memoryUsed) },
                   { label: "Cached Files:", value: memory(s.cachedFiles) },
                   { label: "Swap Used:", value: memory(s.swapUsed) }],
            right: [{ label: "App Memory:", value: memory(s.appMemory) },
                    { label: "Wired Memory:", value: memory(s.wiredMemory) },
                    { label: "Compressed:", value: memory(s.compressedMemory) }] };
        case 2: return {
            left: [],
            right: s.battery ? [{ label: "Remaining charge:", value: Math.round(s.batteryCharge) + "%" },
                                { label: s.batteryCharging ? "Time until full:" : "Time remaining:", value: hours(s.batteryHours) }]
                             : [{ label: "Battery:", value: "None" }] };
        case 3: return {
            left: [{ label: "Reads in:", value: count(s.diskReads), color: Look.inColor },
                   { label: "Writes out:", value: count(s.diskWrites), color: Look.outColor },
                   { label: "Reads in/sec:", value: count(s.diskReadsRate) },
                   { label: "Writes out/sec:", value: count(s.diskWritesRate) }],
            right: [{ label: "Data read:", value: bytes(s.diskReadBytes), color: Look.inColor },
                    { label: "Data written:", value: bytes(s.diskWriteBytes), color: Look.outColor },
                    { label: "Data read/sec:", value: bytes(s.diskReadBytesRate) },
                    { label: "Data written/sec:", value: bytes(s.diskWriteBytesRate) }] };
        default: return {
            left: [{ label: "Packets in:", value: count(s.netInPackets), color: Look.inColor },
                   { label: "Packets out:", value: count(s.netOutPackets), color: Look.outColor },
                   { label: "Packets in/sec:", value: count(s.netInPacketsRate) },
                   { label: "Packets out/sec:", value: count(s.netOutPacketsRate) }],
            right: [{ label: "Data received:", value: bytes(s.netInBytes), color: Look.inColor },
                    { label: "Data sent:", value: bytes(s.netOutBytes), color: Look.outColor },
                    { label: "Data received/sec:", value: bytes(s.netInBytesRate) },
                    { label: "Data sent/sec:", value: bytes(s.netOutBytesRate) }] };
        }
    }

    // The box.
    Rectangle {
        id: box
        x: Math.round((parent.width - width) / 2)
        y: Look.boxTop
        width: 2 * footer.side + footer.middle
        height: Look.boxHeight
        radius: Look.boxRadius
        color: "transparent"
        border.width: 1
        border.color: footer.rule

        Row {
            anchors.fill: parent

            // Memory and Energy have their graph first.
            Loader {
                active: footer.tab === 1 || footer.tab === 2
                visible: active
                width: active ? (footer.tab === 2 && footer.figures.left.length === 0 && !footer.s.battery ? box.width - footer.side : footer.side) : 0
                height: parent.height
                sourceComponent: footer.tab === 1 ? pressureGraph : energyGraph
            }
            Figures {
                visible: footer.tab !== 2
                width: visible ? (footer.tab === 1 ? footer.middle : footer.side) : 0
                height: parent.height
                rows: footer.figures.left
                divided: footer.tab === 1
            }
            Loader {
                active: footer.tab === 0 || footer.tab === 3 || footer.tab === 4 || (footer.tab === 2 && footer.s.battery === true)
                visible: active
                width: active ? footer.middle : 0
                height: parent.height
                sourceComponent: footer.tab === 0 ? cpuGraph : footer.tab === 2 ? batteryGraph : footer.tab === 3 ? diskGraph : networkGraph
            }
            Figures {
                width: footer.side
                height: parent.height
                rows: footer.figures.right
                divided: true
            }
        }
    }

    // A column of figures: the label at the left, the value at the right, a hairline under
    // each but the last.
    component Figures: Item {
        id: figures
        property var rows: []
        // A hairline before it, between it and what is at its left.
        property bool divided: false

        Rectangle {
            visible: figures.divided
            width: 1
            height: parent.height
            color: footer.rule
        }
        Column {
            x: Look.figureInset
            y: 4
            width: parent.width - 2 * Look.figureInset + 1
            Repeater {
                model: figures.rows
                Item {
                    id: line
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: Look.figureRow
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.modelData.label
                        font.pixelSize: Look.figureFontSize
                        color: Tokens.colors.labelsPrimary
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: line.modelData.value
                        font.pixelSize: Look.figureFontSize
                        font.features: { "tnum": 1 }
                        color: line.modelData.color !== undefined ? line.modelData.color : Tokens.colors.labelsPrimary
                    }
                    Rectangle {
                        visible: line.index < figures.rows.length - 1
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: footer.rule
                    }
                }
            }
        }
    }

    // A graph with its title over it in small capitals, a hairline under the title, and a
    // hairline before it. A title with `choices` is a menu of what the graph shows.
    component Panel: Item {
        id: panel
        property string title
        property var choices: []
        property int chosen: 0
        signal choose(int index)
        default property alias graph: area.data

        Rectangle {
            width: 1
            height: parent.height
            color: footer.rule
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.graphTitleY - height / 2
            spacing: 3
            Text {
                text: panel.title.toUpperCase()
                font.pixelSize: Look.graphTitleSize
                font.weight: Font.DemiBold
                font.letterSpacing: 0.3
                color: Tokens.colors.labelsSecondary
            }
            Glyph {
                visible: panel.choices.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                kind: "chevronDown"
                size: 8
                weight: Font.DemiBold
                color: Tokens.colors.labelsSecondary
            }
        }
        ActionArea {
            label: qsTr("Graph options")
            anchors.fill: undefined
            enabled: panel.choices.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: 120
            height: Look.graphRuleY
            onClicked: choiceMenu.popup()
        }
        Menu {
            id: choiceMenu
            popupType: T.Popup.Window
            Repeater {
                model: panel.choices
                MenuItem {
                    required property string modelData
                    required property int index
                    text: modelData
                    checkable: true
                    checked: index === panel.chosen
                    onTriggered: panel.choose(index)
                }
            }
        }
        Rectangle {
            x: Look.graphInset
            y: Look.graphRuleY
            width: parent.width - 2 * Look.graphInset
            height: 1
            color: footer.rule
        }
        Item {
            id: area
            x: Look.graphInset
            y: Look.graphRuleY + 2
            width: parent.width - 2 * Look.graphInset
            height: parent.height - y - 4
        }
    }

    Component {
        id: cpuGraph
        Panel {
            title: "CPU Load"
            Graph {
                anchors.fill: parent
                series: [footer.h.cpuSystem || [], footer.h.cpuUser || []]
                colors: [Look.systemColor, Look.userColor]
            }
        }
    }
    Component {
        id: pressureGraph
        Panel {
            title: "Memory Pressure"
            Graph {
                anchors.fill: parent
                mode: "levels"
                series: [footer.h.memoryPressure || []]
                levels: footer.h.memoryPressureLevel || []
            }
        }
    }
    Component {
        id: energyGraph
        Panel {
            title: "Energy Impact"
            Graph {
                anchors.fill: parent
                series: [footer.h.energy || []]
                colors: [Look.userColor]
                maximum: {
                    const values = footer.h.energy || [];
                    return Math.max(10, ...values) * 1.1;
                }
            }
        }
    }
    Component {
        id: batteryGraph
        Panel {
            title: "Battery"
            Graph {
                anchors.fill: parent
                series: [footer.h.battery || []]
                colors: [Look.pressureColors[0]]
            }
        }
    }
    Component {
        id: diskGraph
        Panel {
            title: footer.diskData ? "Data" : "IO"
            choices: ["IO", "Data"]
            chosen: footer.diskData ? 1 : 0
            onChoose: index => footer.diskData = index === 1
            Graph {
                anchors.fill: parent
                mode: "mirrored"
                series: footer.diskData ? [footer.h.diskReadBytes || [], footer.h.diskWriteBytes || []]
                                        : [footer.h.diskReads || [], footer.h.diskWrites || []]
                colors: [Look.inColor, Look.outColor]
            }
        }
    }
    Component {
        id: networkGraph
        Panel {
            title: footer.networkData ? "Data" : "Packets"
            choices: ["Packets", "Data"]
            chosen: footer.networkData ? 1 : 0
            onChoose: index => footer.networkData = index === 1
            Graph {
                anchors.fill: parent
                mode: "mirrored"
                series: footer.networkData ? [footer.h.netInBytes || [], footer.h.netOutBytes || []]
                                           : [footer.h.netInPackets || [], footer.h.netOutPackets || []]
                colors: [Look.inColor, Look.outColor]
            }
        }
    }
}

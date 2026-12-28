pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSActivityMonitor

// A process's inspector, as Activity Monitor's Info opens it: a window of its own named for
// the process and its number, with its parent, group, user and % CPU at the top, then a tab
// each for its memory, its statistics and the files and ports it has open, and Quit at the
// foot. It looks again each time the list does. Sampling, which records where each thread
// is, is left out: reading another program's stacks needs a debugger WaveOS does not have.
Window {
    id: inspector

    required property int pid
    required property var host
    property var info: monitor.inspect(pid)
    property int page: 0

    width: 470
    height: 520
    minimumWidth: 420
    minimumHeight: 420
    title: (info.name || "Process") + " (" + pid + ")"
    color: Tokens.colors.windowBackground

    onClosing: destroy()

    Connections {
        target: monitor
        function onUpdated() {
            const next = monitor.inspect(inspector.pid);
            if (next.name === undefined) {
                inspector.close();
            } else {
                inspector.info = next;
            }
        }
    }
    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: inspector.close()
    }

    readonly property var summary: [
        ["Parent Process:", info.parent || "—"],
        ["Process Group:", info.group || "—"],
        ["User:", info.user || "—"],
        ["% CPU:", Number(info.cpu || 0).toFixed(2)],
        ["Running For:", info.runningFor || "—"],
    ]
    readonly property var memoryRows: [
        ["Real Memory Size:", info.realMemory || "—"],
        ["Virtual Memory Size:", info.virtualMemory || "—"],
        ["Shared Memory Size:", info.sharedMemory || "—"],
        ["Private Memory Size:", info.privateMemory || "—"],
        ["Swapped Memory Size:", info.swappedMemory || "—"],
    ]
    readonly property var statisticsRows: [
        ["Threads:", String(info.threads || 0)],
        ["CPU Time:", info.cpuTime || "—"],
        ["Context Switches:", info.switches || "—"],
        ["Faults:", info.faults || "—"],
        ["Page Ins:", info.pageIns || "—"],
        ["Executable:", info.executable || "—"],
        ["Command:", info.command || "—"],
    ]

    Column {
        x: 20
        y: 16
        width: parent.width - 40
        spacing: 2

        Repeater {
            model: inspector.summary
            Pair {}
        }
    }

    SegmentedControl {
        id: pages
        anchors.horizontalCenter: parent.horizontalCenter
        y: 130
        model: ["Memory", "Statistics", "Open Files and Ports"]
        currentIndex: inspector.page
        onActivated: index => inspector.page = index
    }

    Rectangle {
        id: box
        x: 20
        y: pages.y + pages.height / 2
        width: parent.width - 40
        height: parent.height - y - 60
        radius: 6
        color: Tokens.colors.fillsOpaqueQuaternary
        border.width: 1
        border.color: Tokens.colors.labelsQuinary
        z: -1

        Column {
            x: 16
            y: pages.height / 2 + 14
            width: parent.width - 32
            spacing: 2
            visible: inspector.page < 2
            Repeater {
                model: inspector.page === 0 ? inspector.memoryRows : inspector.statisticsRows
                Pair {}
            }
        }

        ListView {
            x: 12
            y: pages.height / 2 + 10
            width: parent.width - 24
            height: parent.height - y - 8
            visible: inspector.page === 2
            clip: true
            model: inspector.info.files || []
            T.ScrollBar.vertical: ScrollBar {}
            delegate: Text {
                required property string modelData
                width: ListView.view.width
                text: modelData
                elide: Text.ElideMiddle
                font.pixelSize: WindowMetrics.caption
                font.family: "monospace"
                color: Tokens.colors.labelsPrimary
                topPadding: 1
                bottomPadding: 1
            }
            Text {
                anchors.centerIn: parent
                width: parent.width - 20
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: inspector.info.filesReadable === false
                text: "The files and ports of another user's process can only be read by an administrator."
                font.pixelSize: Tokens.calloutRegular.pixelSize
                color: Tokens.colors.labelsSecondary
            }
        }
    }

    PushButton {
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        text: "Quit"
        enabled: inspector.pid > 1
        onClicked: {
            inspector.host.selectedPid = inspector.pid;
            inspector.host.requestActivate();
            inspector.host.quitSelected();
        }
    }

    // A label and its value, the labels in a column of their own.
    component Pair: Row {
        required property var modelData
        spacing: 8
        Text {
            width: 150
            horizontalAlignment: Text.AlignRight
            text: parent.modelData[0]
            font.pixelSize: Tokens.calloutRegular.pixelSize
            color: Tokens.colors.labelsSecondary
        }
        Text {
            width: (parent.parent ? parent.parent.width : 300) - 158
            text: parent.modelData[1]
            elide: Text.ElideMiddle
            font.pixelSize: Tokens.calloutRegular.pixelSize
            font.features: { "tnum": 1 }
            color: Tokens.colors.labelsPrimary
        }
    }
}

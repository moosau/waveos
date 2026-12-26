import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import QtQuick.Controls

// The last page before anything is changed: what is about to be done.
Step {
    title: "Ready to Install"
    subtitle: "Look these over. Installing starts when you press Install."

    // What a step says it will do, in the words it is asked for in. The disk's step gives a
    // line for each part it makes; what matters of them is whether what is there is erased.
    function plain(title, message) {
        const text = String(message);
        const words = text.replace(/<br ?\/?>/gi, "\n").replace(/<[^>]+>/g, "");
        const erased = words.match(/Erase disk (\S+)(?: \(([^)]*)\))?/i);
        if (erased) {
            return "Everything on the disk" + (erased[2] ? " “" + erased[2] + "”" : "") + " (" + erased[1] + ") is deleted, and WaveOS is installed on it.";
        }
        const zone = words.match(/timezone to ([^\s.]+(?:\/[^\s.]+)*)/i);
        if (zone) {
            const language = words.match(/language will be set to ([^.]+)\./i);
            return "Time zone: " + zone[1].split("/").pop().replace(/_/g, " ") + (language ? "\nLanguage: " + language[1] : "");
        }
        const layout = words.match(/layout has been set to ([^.]+)\./i);
        if (layout) {
            return "Layout: " + layout[1].replace("/Default", "");
        }
        return text;
    }

    ListView {
        anchors.fill: parent
        clip: true
        spacing: 10
        boundsBehavior: Flickable.StopAtBounds
        model: config.summaryModel
        ScrollBar.vertical: ScrollBar {}

        delegate: Rectangle {
            id: entry
            required property var model

            width: ListView.view.width - 10
            height: words.implicitHeight + 24
            radius: Look.listRadius
            color: Look.list
            border.width: 1
            border.color: Look.fieldBorder

            Column {
                id: words
                x: 16
                y: 12
                width: parent.width - 32
                spacing: 4

                Text {
                    width: parent.width
                    text: entry.model.title === "Partitions" ? "Disk" : entry.model.title
                    color: Look.text
                    font.pixelSize: Look.textSize
                    font.weight: Font.Bold
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    textFormat: Text.AutoText
                    text: plain(entry.model.title, entry.model.message)
                    color: Look.textDim
                    font.pixelSize: Look.textSize - 1
                }
            }
        }
    }
}

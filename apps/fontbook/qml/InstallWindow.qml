pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFontBook

// A font file opened from outside Font Book (a double click in Files):
// a window of its own named after the font, its typefaces in a pop-up, the alphabet and a
// sentence drawn in it, and at the foot whether it is installed, with Install Font. A font
// that fails validation says why and cannot be installed; once installed, Font Book opens
// on it.
Window {
    id: preview

    required property string path
    required property var library

    readonly property var opened: FontLibrary.openFile(path)
    property int styleIndex: 0
    property bool installing: false
    property bool done: false
    readonly property var style: opened.ok ? opened.styles[styleIndex] : null
    readonly property bool blocked: !opened.ok || opened.problems.length > 0

    title: opened.ok ? opened.family + (style && style.style !== "Regular" ? " " + style.style : "") : opened.fileName
    width: 620
    height: 440
    minimumWidth: 420
    minimumHeight: 300
    color: Tokens.colors.windowBackground

    Connections {
        target: FontLibrary
        enabled: preview.installing
        function onInstalled() {
            preview.installing = false;
            preview.done = true;
            preview.library.openFamily(preview.opened.family);
            preview.library.show();
            preview.library.raise();
            preview.library.requestActivate();
            preview.close();
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 20

        PopUpButton {
            id: styles
            visible: preview.opened.ok && preview.opened.styles.length > 1
            model: preview.opened.ok ? preview.opened.styles.map(s => s.style) : []
            currentIndex: preview.styleIndex
            onActivated: index => preview.styleIndex = index
        }

        Flickable {
            id: sampleArea
            y: styles.visible ? styles.height + 14 : 0
            width: parent.width
            height: parent.height - y - foot.height - 16
            contentHeight: sampleColumn.height
            clip: true
            Column {
                id: sampleColumn
                width: sampleArea.width
                spacing: 14
                Text {
                    width: parent.width
                    visible: preview.opened.ok
                    text: preview.opened.sample === "Aa" ? Look.alphabet : String(preview.opened.sample).repeat(14)
                    color: Tokens.colors.labelsPrimary
                    font.family: preview.opened.qtFamily || ""
                    font.styleName: preview.style ? preview.style.style : ""
                    font.pixelSize: 34
                    wrapMode: Text.WrapAnywhere
                }
                Text {
                    width: parent.width
                    visible: preview.opened.ok
                    text: preview.opened.sample === "Aa" ? Look.pangram : String(preview.opened.sample).repeat(8)
                    color: Tokens.colors.labelsPrimary
                    font.family: preview.opened.qtFamily || ""
                    font.styleName: preview.style ? preview.style.style : ""
                    font.pixelSize: Tokens.title1Regular.pixelSize
                    wrapMode: Text.Wrap
                }
                Text {
                    width: parent.width
                    visible: !preview.opened.ok
                    text: "“" + preview.opened.fileName + "” isn’t a font Font Book can open."
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Tokens.title3Regular.pixelSize
                    wrapMode: Text.Wrap
                }
            }
        }

        Item {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: 34

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - installButton.width - 20
                Text {
                    width: parent.width
                    text: preview.installing ? "Installing…"
                        : preview.blocked ? "This font can’t be installed."
                        : preview.opened.installed ? "Installed" : "Not Installed"
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.body
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: preview.opened.ok ? preview.opened.problems.concat(preview.opened.warnings).join(" ") : ""
                    color: preview.blocked ? Tokens.colors.accentsRed : Tokens.colors.labelsTertiary
                    font.pixelSize: WindowMetrics.caption
                    elide: Text.ElideRight
                }
            }
            PushButton {
                id: installButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: preview.opened.ok && preview.opened.installed ? "Open in Font Book" : "Install Font"
                style: PushButton.Preferred
                enabled: !preview.blocked && !preview.installing
                onClicked: {
                    if (preview.opened.installed) {
                        preview.library.openFamily(preview.opened.family);
                        preview.library.show();
                        preview.library.raise();
                        preview.close();
                        return;
                    }
                    preview.installing = true;
                    const error = FontLibrary.install([preview.opened.file]);
                    if (error !== "") {
                        preview.installing = false;
                        failed.title = error;
                        failed.open();
                    }
                }
            }
        }
    }

    Alert {
        id: failed
        buttons: ["OK"]
        defaultButton: 0
    }
}

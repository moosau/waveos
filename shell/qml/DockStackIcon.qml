import QtQuick
import org.kde.kirigami.primitives as Kirigami

// A file or folder of a stack: a picture shows itself, a folder is the kit's, and anything
// else has the icon theme's picture for its kind, found by its suffix.
Item {
    id: icon

    property string name
    property url address
    property bool folder: false
    property bool dark: false

    readonly property string suffix: name.lastIndexOf(".") > 0 ? name.slice(name.lastIndexOf(".") + 1).toLowerCase() : ""
    readonly property bool pictured: !folder && ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg"].includes(suffix)
    readonly property string kind: {
        const kinds = {
            "application-pdf": ["pdf"],
            "application-x-archive": ["zip", "tar", "gz", "tgz", "xz", "bz2", "zst", "7z", "rar"],
            "application-vnd.debian.binary-package": ["deb"],
            "application-x-cd-image": ["iso", "img", "dmg"],
            "audio-x-generic": ["mp3", "m4a", "ogg", "oga", "flac", "wav", "opus", "aac"],
            "video-x-generic": ["mp4", "mkv", "mov", "webm", "avi", "m4v"],
            "text-plain": ["txt", "md", "log", "csv"],
            "text-html": ["html", "htm"],
            "x-office-document": ["doc", "docx", "odt", "rtf"],
            "x-office-spreadsheet": ["xls", "xlsx", "ods"],
            "x-office-presentation": ["ppt", "pptx", "odp"],
            "text-x-script": ["sh", "py", "js", "json", "xml", "c", "cpp", "h"],
            "application-x-executable": ["appimage", "run", "bin"],
            "font-x-generic": ["ttf", "otf", "woff", "woff2"]
        };
        return Object.keys(kinds).find(key => kinds[key].includes(suffix)) ?? "application-octet-stream";
    }

    Kirigami.Icon {
        anchors.fill: parent
        visible: !icon.pictured
        source: icon.folder ? "file:///usr/share/waveos/icons/" + (icon.dark ? "dark" : "light") + "/folder.png" : icon.kind
    }
    Image {
        anchors.fill: parent
        visible: icon.pictured
        source: icon.pictured ? icon.address : ""
        sourceSize: Qt.size(256, 256)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }
}

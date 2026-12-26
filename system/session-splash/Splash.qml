/*
    SPDX-FileCopyrightText: 2026 WaveOS contributors

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtCore
import QtQuick
import org.kde.kirigami as Kirigami

// From the password to the desktop: the login screen's picture stays up, with its spinner
// where it was, until the desktop is there behind it, as in WaveOS.

Rectangle {
    id: root
    color: "black"

    // Plasma drives this from 0 to 6 while the session comes up.
    property int stage

    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation)
    readonly property string userName: home.split("/").pop()
    // The account's own picture, as the login screen showed it; at its first login there is
    // none yet, and the login screen showed the default. waveos-publish-wallpaper keeps a
    // link in the account's own home to its newest valid copy (login/wallpaper), which this
    // session can read where the shared directory's file name cannot be predicted.
    readonly property url publishedWallpaper: encodeURI("file://" + home + "/.local/state/waveos/published-wallpaper")
    readonly property url defaultWallpaper: "file:///usr/share/wallpapers/Next/contents/images/6016x6016.jpg"

    Image {
        id: wallpaper
        anchors.fill: parent
        // Read before the splash is first shown, and only as large as the screen: read whole
        // and in the background, the screen was black for seconds more.
        asynchronous: false
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: Math.max(root.width, root.height * 1.6) * Screen.devicePixelRatio
        source: root.width > 0 ? root.publishedWallpaper : ""
        onStatusChanged: {
            if (status === Image.Error && source !== root.defaultWallpaper) {
                source = root.defaultWallpaper;
            }
        }
    }

    // The login screen's spinner (login/interface/components/Spinner.qml), 16 across, its
    // middle 57 from the bottom, as theme.conf puts it there: eight spokes, the brightest
    // going round them, each fading behind it.
    Item {
        id: spinner

        readonly property int spokes: 8
        property int lit: 0

        width: 16
        height: 16
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 49

        Repeater {
            model: spinner.spokes

            Item {
                id: spoke
                required property int index
                readonly property int age: (spinner.lit - index + spinner.spokes) % spinner.spokes
                anchors.fill: parent
                rotation: index * 360 / spinner.spokes

                Rectangle {
                    width: 2
                    height: spinner.height * 0.28
                    radius: 1
                    x: (parent.width - width) / 2
                    antialiasing: true
                    color: "white"
                    opacity: 1 - 0.75 * spoke.age / (spinner.spokes - 1)
                }
            }
        }
        NumberAnimation on lit {
            from: 0
            to: spinner.spokes
            duration: 800
            loops: Animation.Infinite
        }
    }

    Text {
        anchors {
            bottom: parent.bottom
            right: parent.right
            margins: Kirigami.Units.gridUnit
        }
        color: "#eff0f1"
        text: "WaveOS"
        Accessible.name: text
        Accessible.role: Accessible.StaticText
    }
}

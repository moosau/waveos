pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSFiles

// Quick Look, as WaveOS has it: Space on a file in Files shows it whole in a window of its
// own over Files's, sized to fit what it shows; the arrows go on through what is
// selected (or the folder), and Space or Escape closes it. Along its top: close and full
// screen at the left, the file's name in the middle, and "Open with" its app at the right.
// (Drawn as WaveOS has it, with the kit's window and its figures.)
Window {
    id: look

    // The Files window it belongs to, and the file shown (FolderModel.itemAt's).
    required property Window host
    signal step(int delta)
    property var item: null
    readonly property var opener: item && !item.isDir ? (FileOps.appsFor(item.mimeType)[0] || null) : null

    // Shows `item`, sized to fit it; or follows the selection while open.
    function showItem(next) {
        content.stop();
        item = next;
        if (!next)
            return;
        const before = Qt.size(width, height);
        fit();
        // The window manager takes a window's size from it only as it is shown: one that
        // is already showing and must be another size is shown again at its new size.
        if (visible && visibility !== Window.FullScreen && (before.width !== width || before.height !== height)) {
            visible = false;
            visible = true;
        } else if (!visible) {
            visible = true;
        }
        requestActivate();
    }
    function fit() {
        // Between the menu bar and the Dock, which the screen's free room does not leave out.
        const top = Screen.virtualY + Look.quickLookTop;
        const bottom = Screen.virtualY + Screen.desktopAvailableHeight - Look.quickLookBottom;
        // The window manager puts it over the middle of its Files window, as WaveOS does
        // (a program cannot place its windows on Wayland): it is only as tall as fits
        // there.
        const middle = host ? host.y + host.height / 2 : (top + bottom) / 2;
        const tall = Math.min(bottom - top, 2 * Math.min(middle - top, bottom - middle));
        const room = Qt.size(Screen.desktopAvailableWidth * Look.quickLookMost, Math.max(Look.quickLookMinimumHeight, tall));
        const want = content.natural;
        const scale = Math.min(1, room.width / want.width, (room.height - Look.quickLookBarHeight) / want.height);
        width = Math.max(Look.quickLookMinimumWidth, Math.round(want.width * scale));
        height = Math.max(Look.quickLookMinimumHeight, Math.round(want.height * scale) + Look.quickLookBarHeight);
    }
    function dismiss() {
        content.stop();
        visible = false;
        if (host)
            host.requestActivate();
    }

    transientParent: host
    title: item ? item.name : "Quick Look"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    visible: false
    minimumWidth: Look.quickLookMinimumWidth
    minimumHeight: Look.quickLookMinimumHeight


    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: look
        shown: look.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: look.shadowColor.a
        edge: look.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent
        readonly property real radius: look.visibility === Window.FullScreen ? 0 : Tokens.windowRadius
        focus: true

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Space && !(event.modifiers & Qt.ShiftModifier)) {
                look.dismiss();
            } else if (event.key === Qt.Key_Escape) {
                if (look.visibility === Window.FullScreen)
                    look.showNormal();
                else
                    look.dismiss();
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                look.step(-1);
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                look.step(1);
            } else if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_O || event.key === Qt.Key_Down)) {
                FileOps.open([look.item.url]);
                look.dismiss();
            } else {
                return;
            }
            event.accepted = true;
        }

        SquircleRect {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            color: "white"
            visible: false
            layer.enabled: true
        }

        Item {
            anchors.fill: parent
            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Rectangle {
                anchors.fill: parent
                color: Tokens.colors.windowBackground
            }

            FilePreview {
                id: content
                y: Look.quickLookBarHeight
                width: parent.width
                height: parent.height - y
                item: look.item
                autoplay: true
            }

            // The bar along the top: drags the window, and holds its buttons and name.
            Rectangle {
                width: parent.width
                height: Look.quickLookBarHeight
                color: Tokens.colors.windowBackground

                MouseArea {
                    anchors.fill: parent
                    onPressed: look.startSystemMove()
                    onDoubleClicked: look.visibility === Window.FullScreen ? look.showNormal() : look.showFullScreen()
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.colors.labelsQuinary
                }

                // Close and full screen: round glyph buttons, as Quick Look's own.
                Row {
                    id: closeButtons
                    x: Look.quickLookEdge
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: [{ glyph: "close", act: "close" }, { glyph: "zoom", act: "full" }]
                        Item {
                            id: button
                            required property var modelData
                            width: Look.quickLookButton
                            height: width
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: buttonPress.pressed ? Tokens.colors.fillsOpaquePrimary : buttonHover.hovered ? Tokens.colors.fillsOpaqueSecondary : "transparent"
                            }
                            Glyph {
                                anchors.centerIn: parent
                                width: 11
                                height: 11
                                name: button.modelData.glyph
                                size: 11
                                weight: Font.DemiBold
                                color: Tokens.colors.labelsSecondary
                            }
                            HoverHandler {
                                id: buttonHover
                            }
                            TapHandler {
                                id: buttonPress
                                onTapped: {
                                    if (button.modelData.act === "close")
                                        look.dismiss();
                                    else if (look.visibility === Window.FullScreen)
                                        look.showNormal();
                                    else
                                        look.showFullScreen();
                                }
                            }
                        }
                    }
                }

                // The name in the middle, or as near it as the buttons either side leave room.
                Text {
                    readonly property real start: closeButtons.x + closeButtons.width + Look.quickLookEdge
                    readonly property real end: openButton.visible ? openButton.x - Look.quickLookEdge : parent.width - Look.quickLookEdge
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, Math.min(implicitWidth, end - start))
                    x: Math.max(start, Math.min(end - width, (parent.width - width) / 2))
                    elide: Text.ElideMiddle
                    text: look.item ? look.item.name : ""
                    font.pixelSize: WindowMetrics.body
                    font.weight: Font.DemiBold
                    color: Tokens.colors.labelsPrimary
                }

                // Open with its app.
                PushButton {
                    id: openButton
                    anchors.right: parent.right
                    anchors.rightMargin: Look.quickLookEdge
                    anchors.verticalCenter: parent.verticalCenter
                    visible: look.opener !== null
                    text: look.opener ? "Open with " + look.opener.name : ""
                    onClicked: {
                        FileOps.open([look.item.url]);
                        look.dismiss();
                    }
                }
            }
        }

        // The line just inside a dark window.
        SquircleRect {
            anchors.fill: parent
            visible: Tokens.dark
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }
}

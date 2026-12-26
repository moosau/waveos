pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSClock

// The Clock's window: a toolbar with the traffic lights at the left, the
// four pages' tabs in a capsule of glass in the middle (World Clock, Alarms, Stopwatch,
// Timers; ⌃1 to ⌃4) and + at the right; the page chosen under it. The window draws its own
// frame, with the design system's corners and shadow.
Window {
    id: window

    enum Page {
        World,
        Alarms,
        Stopwatch,
        Timers
    }

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: ["World Clock", "Alarms", "Stopwatch", "Timers"][prefs.page] || "Clock"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs
        property int page: Main.World
        // World Clock's cities, by their time zones (a JSON list); at first, here and three
        // of the world's great cities.
        property string cities: JSON.stringify([cities_.localZone, "America/New_York", "Europe/London", "Asia/Tokyo"]
                                               .filter((z, i, all) => all.indexOf(z) === i))
        // The stopwatch: whether it runs, since when, what it had counted before, its laps
        // and whether its face is shown.
        property bool swRunning: false
        property real swStartedAt: 0
        property real swAccumulated: 0
        property string swLaps: "[]"
        property bool swAnalog: false
    }
    // The program's Cities, under another name where `cities` is the settings' list.
    readonly property var cities_: cities

    Component.onCompleted: {
        const pages = { world: Main.World, alarms: Main.Alarms, stopwatch: Main.Stopwatch, timers: Main.Timers };
        if (startPage in pages)
            prefs.page = pages[startPage];
    }

    function showPage(page) {
        prefs.page = page;
    }
    function add() {
        if (prefs.page === Main.World)
            picker.open();
        else if (prefs.page === Main.Alarms)
            alarmsPage.addAlarm();
        else if (prefs.page === Main.Timers)
            timersPage.startNew();
    }

    Connections {
        target: door
        function onActivated() {
            window.show();
            window.raise();
            window.requestActivate();
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
        prefs: prefs
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }

    // ---- the window's frame ----------------------------------------------------------
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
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
                color: Tokens.dark ? Look.windowDark : Tokens.colors.windowBackground
            }

            Item {
                id: pages
                y: Look.toolbarHeight
                width: parent.width
                height: parent.height - y

                WorldClockPage {
                    anchors.fill: parent
                    visible: prefs.page === Main.World
                    prefs: prefs
                }
                AlarmsPage {
                    id: alarmsPage
                    anchors.fill: parent
                    visible: prefs.page === Main.Alarms
                }
                StopwatchPage {
                    anchors.fill: parent
                    visible: prefs.page === Main.Stopwatch
                    prefs: prefs
                }
                TimersPage {
                    id: timersPage
                    anchors.fill: parent
                    visible: prefs.page === Main.Timers
                }
            }

            // The toolbar: the room round its controls moves the window.
            WindowMover {
                width: parent.width
                height: Look.toolbarHeight
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }

            // The tabs: a capsule of glass, the page showing on a grey pill.
            Item {
                id: tabs
                x: (parent.width - width) / 2
                y: (Look.toolbarHeight - height) / 2
                width: Look.tabsWidth
                height: Look.tabsHeight

                LiquidWave {
                    anchors.fill: parent
                    size: LiquidWave.Small
                    radius: height / 2
                }
                Row {
                    x: Look.tabInset
                    spacing: Look.tabGap
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: ["World Clock", "Alarms", "Stopwatch", "Timers"]
                        Item {
                            id: tab
                            required property string modelData
                            required property int index
                            readonly property bool current: prefs.page === index
                            width: (Look.tabsWidth - 2 * Look.tabInset - 3 * Look.tabGap) / 4
                            height: Look.tabPill
                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                visible: tab.current || tabPress.pressed
                                color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b,
                                               tabPress.pressed && !tab.current ? 0.08 : (Tokens.dark ? 0.16 : 0.1))
                            }
                            // Between tabs neither of which is chosen, a hairline.
                            Rectangle {
                                x: -Look.tabGap / 2 - 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: Look.tabLineHeight
                                visible: tab.index > 0 && !tab.current && prefs.page !== tab.index - 1
                                color: Qt.rgba(0.5, 0.5, 0.5, 0.3)
                            }
                            Text {
                                anchors.centerIn: parent
                                text: tab.modelData
                                color: Tokens.colors.labelsPrimary
                                font.pixelSize: Look.tabFontSize
                            }
                            MouseArea {
                                id: tabPress
                                anchors.fill: parent
                                onClicked: window.showPage(tab.index)
                            }
                        }
                    }
                }
            }

            GlassButton {
                implicitHeight: Look.plusSize
                symbol: "qrc:/symbols/plus.svg"
                symbolSize: Look.plusSymbol
                id: plus
                x: parent.width - width - Look.plusEnd
                y: (Look.toolbarHeight - height) / 2
                visible: prefs.page !== Main.Stopwatch
                onClicked: window.add()
            }
        }

        // The line just inside a dark window (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    CityPicker {
        id: picker
        parent: plus
        x: plus.width - width + 6
        y: plus.height + 8
        onChosen: zone => {
            let list = [];
            try {
                list = JSON.parse(prefs.cities);
            } catch (e) {}
            if (list.indexOf(zone) < 0)
                list.push(zone);
            prefs.cities = JSON.stringify(list);
        }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }
}

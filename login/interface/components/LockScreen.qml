import QtQuick

// What is on screen before an account is picked: the date and time, and the accounts.
// The date and time stay put when the login area takes over from the list.
Item {
    id: lockScreen
    signal loginRequested(userIndex: int)

    readonly property alias users: users
    // False while the login area has the screen.
    property bool listingUsers: true
    // How far above the bottom edge the account list ends.
    property real listMargin: 0

    // The keyboard belongs to the list whenever the list is what is on screen.
    onListingUsersChanged: {
        if (listingUsers)
            users.forceActiveFocus();
    }
    Component.onCompleted: users.forceActiveFocus()

    // Whose way of writing a date and a time is followed.
    readonly property var clockLocale: Config.dateLocale.length > 0 ? Qt.locale(Config.dateLocale) : Qt.locale()

    // The date is three short words: the weekday, then the day and the month in the order
    // the locale puts them ("Sun Nov 15", "Sun 15 Nov").
    readonly property string dateFormat: {
        if (Config.dateFormat.length > 0)
            return Config.dateFormat;
        const written = lockScreen.clockLocale.dateFormat(Locale.LongFormat);
        if (written.indexOf("月") >= 0)
            return "M月d日 dddd";
        if (written.indexOf("월") >= 0)
            return "M월 d일 dddd";
        const fields = written.replace(/'[^']*'/g, "").match(/d+|M+/g) || [];
        const day = fields.findIndex(field => field === "d" || field === "dd");
        const month = fields.findIndex(field => field.charAt(0) === "M");
        return day >= 0 && month >= 0 && day < month ? "ddd d MMM" : "ddd MMM d";
    }

    // The time is the hour and the minutes and nothing else. Empty means a twelve-hour
    // locale, whose hour Qt will not write without AM or PM beside it; timeText() does.
    readonly property string timeFormat: {
        if (Config.clockFormat.length > 0)
            return Config.clockFormat;
        const written = lockScreen.clockLocale.timeFormat(Locale.ShortFormat).replace(/'[^']*'/g, "");
        if (/[aA]/.test(written))
            return "";
        return written.indexOf("HH") >= 0 ? "HH:mm" : "H:mm";
    }

    function timeText(now) {
        if (timeFormat.length > 0)
            return now.toLocaleString(clockLocale, timeFormat);
        const minutes = now.getMinutes();
        return (now.getHours() % 12 || 12) + ":" + (minutes < 10 ? "0" : "") + minutes;
    }

    // The date and, under it, the time. Their sizes and their place are shares of the
    // screen's height, so the clock is as large on a big screen as on a small one. A font's
    // size says little about how tall its letters are, so each size is found from the
    // height wanted: of a capital for the date, of a numeral for the time.
    Item {
        id: clock

        readonly property real dateCapHeight: Math.round(Config.dateHeight * lockScreen.height)
        readonly property real numeralHeight: Math.round(Config.clockHeight * lockScreen.height)
        // Both measured down from the top of this item, which is the top of the date.
        readonly property real dateBaseline: date.visible ? dateCapHeight : 0
        readonly property real timeBaseline: (date.visible ? dateCapHeight + Math.round(Config.dateGap * lockScreen.height) : 0) + numeralHeight
        readonly property bool glassNumerals: Config.clockGlass && root.plainDrawing !== true

        width: Math.max(date.visible ? date.implicitWidth : 0, Config.clockDisplay ? time.implicitWidth : 0)
        height: Config.clockDisplay ? timeBaseline : dateBaseline

        // The font size at which `probe`'s letter is `height` tall.
        function fontSizeFor(height, probe) {
            const share = probe.tightBoundingRect.height / probe.font.pixelSize;
            return Math.max(8, Math.round(height / (share > 0.3 ? share : 0.7)));
        }
        function placeAcross(item) {
            if (Config.clockAlign === "left")
                return 0;
            if (Config.clockAlign === "right")
                return clock.width - item.width;
            return (clock.width - item.width) / 2;
        }

        TextMetrics {
            id: capitalProbe
            font.family: Config.dateFontFamily
            font.weight: Config.dateFontWeight
            font.pixelSize: 100
            text: "H"
        }
        TextMetrics {
            id: numeralProbe
            font.family: Config.clockFontFamily
            font.weight: Config.clockFontWeight
            font.pixelSize: 100
            text: "0"
        }

        WallpaperText {
            id: date
            x: clock.placeAcross(date)
            y: clock.dateBaseline - baselineOffset
            visible: Config.dateDisplay
            font.pixelSize: clock.fontSizeFor(clock.dateCapHeight, capitalProbe)
            font.family: Config.dateFontFamily
            font.weight: Config.dateFontWeight
            color: Config.dateColor

            function updateDate() {
                text = new Date().toLocaleString(lockScreen.clockLocale, lockScreen.dateFormat);
            }
        }

        // The time as plain text: what is shown when the numerals are not glass.
        WallpaperText {
            id: time
            x: clock.placeAcross(time)
            y: clock.timeBaseline - baselineOffset
            visible: Config.clockDisplay && !clock.glassNumerals
            font.pixelSize: clock.fontSizeFor(clock.numeralHeight, numeralProbe)
            font.weight: Config.clockFontWeight
            font.family: Config.clockFontFamily
            color: Config.clockColor

            function updateTime() {
                text = lockScreen.timeText(new Date());
            }
        }

        // The same text once more, never seen itself: it is the outline the glass is cut to.
        Text {
            id: numeralsOutline
            x: time.x
            y: time.y
            visible: false
            layer.enabled: clock.glassNumerals
            layer.smooth: true
            text: time.text
            // The plain time's font, grey smoothing included: a coloured edge here would
            // be cut into the glass.
            font: time.font
            color: "#FFFFFF"
        }
        Glass {
            id: numeralsGlass
            x: time.x
            y: time.y
            width: numeralsOutline.width
            height: numeralsOutline.height
            visible: Config.clockDisplay && clock.glassNumerals
            shape: numeralsOutline
            tint: Config.clockColor
            tintOpacity: Config.clockGlassOpacity
            sheen: 1
            rim: Config.clockGlassRim
            rimWidth: Math.max(1, Config.generalScale)
        }

        Timer {
            id: clockTimer
            interval: 1000
            repeat: true
            running: true
            onTriggered: {
                time.updateTime();
                date.updateDate();
            }
        }

        Component.onDestruction: {
            if (clockTimer) {
                clockTimer.stop();
            }
        }

        anchors {
            // The top is where the date starts, unless a padding says otherwise.
            topMargin: Config.lockScreenPaddingTop || Math.round(Config.clockTop * lockScreen.height)
            rightMargin: Config.lockScreenPaddingRight || (lockScreen.height > 0 ? lockScreen.height / 10 : 50)
            bottomMargin: Config.lockScreenPaddingBottom || (lockScreen.height > 0 ? lockScreen.height / 10 : 50)
            leftMargin: Config.lockScreenPaddingLeft || (lockScreen.height > 0 ? lockScreen.height / 10 : 50)
        }
        Component.onCompleted: {
            lockScreen.alignItem(clock, Config.clockPosition);
            time.updateTime();
            date.updateDate();
            if (Config.enableAnimations)
                wake.start();
        }

        // The clock arrives as the screen appears: out of nothing, a little small, settling
        // to its size the way a damped spring would.
        opacity: Config.enableAnimations ? 0 : 1
        scale: Config.enableAnimations ? Config.motionWakeScale : 1

        ParallelAnimation {
            id: wake
            NumberAnimation {
                target: clock
                property: "opacity"
                to: 1
                duration: Config.motionWake / 2
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: clock
                property: "scale"
                to: 1
                duration: Config.motionWake
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
            }
            // The glass looked through the wallpaper from where the smaller clock was.
            onFinished: numeralsGlass.track()
        }
    }

    UserSelector {
        id: users
        shown: lockScreen.listingUsers
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: lockScreen.listMargin
        }
        onUserChosen: userIndex => lockScreen.loginRequested(userIndex)
    }

    function alignItem(item, pos) {
        switch (pos) {
        case "top-left":
            item.anchors.top = lockScreen.top;
            item.anchors.left = lockScreen.left;
            break;
        case "top-center":
            item.anchors.top = lockScreen.top;
            item.anchors.horizontalCenter = lockScreen.horizontalCenter;
            break;
        case "top-right":
            item.anchors.top = lockScreen.top;
            item.anchors.right = lockScreen.right;
            break;
        case "center-left":
            item.anchors.verticalCenter = lockScreen.verticalCenter;
            item.anchors.left = lockScreen.left;
            break;
        case "center":
            item.anchors.verticalCenter = lockScreen.verticalCenter;
            item.anchors.horizontalCenter = lockScreen.horizontalCenter;
            break;
        case "center-right":
            item.anchors.verticalCenter = lockScreen.verticalCenter;
            item.anchors.right = lockScreen.right;
            break;
        case "bottom-left":
            item.anchors.bottom = lockScreen.bottom;
            item.anchors.left = lockScreen.left;
            break;
        case "bottom-center":
            item.anchors.bottom = lockScreen.bottom;
            item.anchors.horizontalCenter = lockScreen.horizontalCenter;
            break;
        default:
            item.anchors.bottom = lockScreen.bottom;
            item.anchors.right = lockScreen.right;
        }
    }

    Keys.onPressed: function (event) {
        if (event.key === Qt.Key_CapsLock) {
            root.capsLockOn = !root.capsLockOn;
            event.accepted = true;
        }
    }
}

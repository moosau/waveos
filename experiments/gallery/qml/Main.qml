import QtQuick
import QtQuick.Window
import WaveOS.Kit

Window {
    id: rootWindow
    // Sized to fit comfortably inside a 1280x800 display (e.g. the dev VM)
    // while still leaving room for the floating lens beside the app window.
    width: 1180
    height: 740
    visible: true
    title: "WaveOS Gallery"
    color: KitTokens.dark ? "#0B0E18" : "#DCE7F7"

    property string activeSection: "optics"

    // Rich high-contrast live wallpaper canvas so optical bevel refraction and
    // chromatic dispersion are immediately visible through every GlassSurface.
    Item {
        id: wallpaperBackdrop
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: KitTokens.dark ? "#0C152B" : "#B8DCFF" }
                GradientStop { position: 0.45; color: KitTokens.dark ? "#1B163A" : "#E4D8FF" }
                GradientStop { position: 1.0; color: KitTokens.dark ? "#0E1D28" : "#FDE2C8" }
            }
        }

        // Bold luminous color bands & orbs that clearly bend inside the glass bevels
        Rectangle {
            x: parent.width * 0.08; y: parent.height * 0.12
            width: 380; height: 380; radius: 190
            color: KitTokens.dark ? "#2E6BFF" : "#3A8BFF"
            opacity: 0.55
        }
        Rectangle {
            x: parent.width * 0.58; y: parent.height * 0.06
            width: 440; height: 440; radius: 220
            color: KitTokens.dark ? "#FF4E8C" : "#FF6B9D"
            opacity: 0.48
        }
        Rectangle {
            x: parent.width * 0.32; y: parent.height * 0.52
            width: 520; height: 360; radius: 180
            color: KitTokens.dark ? "#00D4AA" : "#34D399"
            opacity: 0.44
        }
        Rectangle {
            x: parent.width * 0.72; y: parent.height * 0.56
            width: 340; height: 340; radius: 170
            color: KitTokens.dark ? "#FFB020" : "#F59E0B"
            opacity: 0.48
        }

        // Crisp high-frequency diagonal grid lines to make lens distortion unmistakable
        Canvas {
            id: gridCanvas
            anchors.fill: parent
            opacity: KitTokens.dark ? 0.22 : 0.20
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = KitTokens.dark ? "#FFFFFF" : "#1D2A44";
                ctx.lineWidth = 1.5;
                const step = 48;
                for (let x = 0; x <= width; x += step) {
                    ctx.beginPath();
                    ctx.moveTo(x, 0);
                    ctx.lineTo(x, height);
                    ctx.stroke();
                }
                for (let y = 0; y <= height; y += step) {
                    ctx.beginPath();
                    ctx.moveTo(0, y);
                    ctx.lineTo(width, y);
                    ctx.stroke();
                }
            }
            Connections {
                target: KitTokens
                function onDarkChanged() { gridCanvas.requestPaint(); }
            }
        }
    }

    // 1. Global Menu Bar (28px, adaptive clear glass)
    Item {
        id: menuBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 28

        GlassSurface {
            anchors.fill: parent
            tier: "clear"
            radius: 0
            backdropSource: wallpaperBackdrop
            shadowEnabled: false
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: KitTokens.space4
            anchors.verticalCenter: parent.verticalCenter
            spacing: KitTokens.space4

            Text {
                text: "◈"
                font.pixelSize: 13
                font.weight: Font.Bold
                color: KitTokens.textPrimary
            }
            Text {
                text: "WaveOS Gallery"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeHeadline
                font.weight: Font.DemiBold
                color: KitTokens.textPrimary
            }
            Repeater {
                model: ["File", "Edit", "View", "Optics", "Window", "Help"]
                Text {
                    required property string modelData
                    text: modelData
                    font.family: KitTokens.fontSans
                    font.pixelSize: KitTokens.typeBody
                    color: KitTokens.textPrimary
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: KitTokens.space4
            anchors.verticalCenter: parent.verticalCenter
            spacing: KitTokens.space3

            Text {
                text: KitTokens.dark ? "Dark" : "Light"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeSubheadline
                color: KitTokens.textSecondary
            }
            Text {
                text: "Fri Dec 25  3:28 PM"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                font.weight: Font.Medium
                color: KitTokens.textPrimary
            }
        }
    }

    // 2. WaveOS AppWindow (20px outer radius + 8px-inset 12px FloatingSidebar)
    Rectangle {
        id: appWindow
        width: Math.min(820, rootWindow.width - 410)
        height: 580
        x: 64
        y: 68
        radius: KitTokens.radiusWindow
        color: KitTokens.bgWindow
        border.width: 1
        border.color: KitTokens.borderHairline

        // Concentric inset Liquid Glass sidebar (20 - 8 = 12px radius)
        FloatingSidebar {
            id: sidebar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: KitTokens.space2
            width: 220
            backdropSource: wallpaperBackdrop
            onCloseClicked: rootWindow.close()

            Text {
                text: "WAVEOS DESIGN"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeCaption
                font.weight: Font.DemiBold
                color: KitTokens.textTertiary
                leftPadding: KitTokens.space2
                topPadding: KitTokens.space1
            }

            SidebarItem {
                text: "Liquid Glass Optics"
                iconGlyph: "◉"
                selected: rootWindow.activeSection === "optics"
                onClicked: rootWindow.activeSection = "optics"
            }
            SidebarItem {
                text: "Core Controls"
                iconGlyph: "◫"
                badgeText: "v1"
                selected: rootWindow.activeSection === "controls"
                onClicked: rootWindow.activeSection = "controls"
            }
            SidebarItem {
                text: "Updates Model"
                iconGlyph: "↻"
                badgeText: "3"
                selected: rootWindow.activeSection === "updates"
                onClicked: rootWindow.activeSection = "updates"
            }
        }

        // Right content pane
        Item {
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: KitTokens.space3

            // Capsule toolbar across top of content region
            Row {
                id: topToolbar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: KitTokens.space3

                CapsuleToolbar {
                    backdropSource: wallpaperBackdrop

                    Button {
                        text: "Optics"
                        variant: rootWindow.activeSection === "optics" ? "prominent" : "glass"
                        pill: true
                        backdropSource: wallpaperBackdrop
                        onClicked: rootWindow.activeSection = "optics"
                    }
                    Button {
                        text: "Controls"
                        variant: rootWindow.activeSection === "controls" ? "prominent" : "glass"
                        pill: true
                        backdropSource: wallpaperBackdrop
                        onClicked: rootWindow.activeSection = "controls"
                    }
                }

                SearchField {
                    placeholderText: "Filter tokens & components..."
                    backdropSource: wallpaperBackdrop
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Scrollable / grouped content
            Flickable {
                anchors.top: topToolbar.bottom
                anchors.topMargin: KitTokens.space4
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                contentHeight: contentColumn.implicitHeight + KitTokens.space4
                clip: true

                Column {
                    id: contentColumn
                    width: parent.width
                    spacing: KitTokens.space4

                    Text {
                        text: "Literal Liquid Glass"
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeLargeTitle
                        font.weight: Font.Bold
                        color: KitTokens.textPrimary
                    }

                    // Appearance & accessibility toggles
                    GroupedCard {
                        Row {
                            width: parent.width
                            spacing: KitTokens.space3

                            Column {
                                width: parent.width - darkToggle.width - KitTokens.space3
                                Text {
                                    text: "Dark Appearance"
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeHeadline
                                    font.weight: Font.DemiBold
                                    color: KitTokens.textPrimary
                                }
                                Text {
                                    text: "Dual-mode semantic tokens + dark optical rim calibration"
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeSubheadline
                                    color: KitTokens.textSecondary
                                }
                            }
                            Toggle {
                                id: darkToggle
                                checked: KitTokens.dark
                                onToggled: (v) => KitTokens.dark = v
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

                        Row {
                            width: parent.width
                            spacing: KitTokens.space3

                            Column {
                                width: parent.width - rtToggle.width - KitTokens.space3
                                Text {
                                    text: "Reduce Transparency"
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeHeadline
                                    font.weight: Font.DemiBold
                                    color: KitTokens.textPrimary
                                }
                                Text {
                                    text: "Swaps optical refraction shaders to solid high-contrast surfaces"
                                    font.family: KitTokens.fontSans
                                    font.pixelSize: KitTokens.typeSubheadline
                                    color: KitTokens.textSecondary
                                }
                            }
                            Toggle {
                                id: rtToggle
                                checked: KitTokens.reducedTransparency
                                onToggled: (v) => KitTokens.reducedTransparency = v
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: KitTokens.borderHairline }

                        // Accent color picker
                        Row {
                            width: parent.width
                            spacing: KitTokens.space2

                            Text {
                                text: "Accent"
                                font.family: KitTokens.fontSans
                                font.pixelSize: KitTokens.typeHeadline
                                font.weight: Font.DemiBold
                                color: KitTokens.textPrimary
                                anchors.verticalCenter: parent.verticalCenter
                                width: 80
                            }

                            Repeater {
                                model: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                                Rectangle {
                                    required property string modelData
                                    width: 22; height: 22; radius: 11
                                    color: KitTokens.dark
                                        ? KitTokens.accentPresets[modelData].dark
                                        : KitTokens.accentPresets[modelData].light
                                    border.width: KitTokens.accentName === modelData ? 2.5 : 1
                                    border.color: KitTokens.accentName === modelData ? KitTokens.textPrimary : KitTokens.borderHairline

                                    TapHandler { onTapped: KitTokens.accentName = modelData }
                                }
                            }
                        }
                    }

                    // Live GPU shader optical tuning
                    GroupedCard {
                        Text {
                            text: "Live Shader Optics (All GlassSurfaces)"
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeHeadline
                            font.weight: Font.DemiBold
                            color: KitTokens.textPrimary
                        }

                        Slider {
                            id: refractionSlider
                            width: parent.width
                            label: "Bevel Refraction"
                            from: 0.0; to: 2.0
                            value: KitTokens.glassRefractionScale
                            valueSuffix: "x"
                            onValueChanged: KitTokens.glassRefractionScale = value
                            // Keep the handle in sync when optics are reset externally
                            // (a Slider drag breaks its initial declarative value binding).
                            Binding { target: refractionSlider; property: "value"; value: KitTokens.glassRefractionScale }
                        }
                        Slider {
                            id: dispersionSlider
                            width: parent.width
                            label: "Chromatic Dispersion"
                            from: 0.0; to: 3.0
                            value: KitTokens.glassDispersionScale
                            valueSuffix: "x"
                            onValueChanged: KitTokens.glassDispersionScale = value
                            Binding { target: dispersionSlider; property: "value"; value: KitTokens.glassDispersionScale }
                        }
                        Slider {
                            id: blurSlider
                            width: parent.width
                            label: "Backdrop Blur"
                            from: 0.0; to: 1.8
                            value: KitTokens.glassBlurScale
                            valueSuffix: "x"
                            onValueChanged: KitTokens.glassBlurScale = value
                            Binding { target: blurSlider; property: "value"; value: KitTokens.glassBlurScale }
                        }
                        Slider {
                            id: specularSlider
                            width: parent.width
                            label: "Specular Rim Glint"
                            from: 0.0; to: 2.0
                            value: KitTokens.glassSpecularScale
                            valueSuffix: "x"
                            onValueChanged: KitTokens.glassSpecularScale = value
                            Binding { target: specularSlider; property: "value"; value: KitTokens.glassSpecularScale }
                        }
                    }

                    // Button showcase
                    GroupedCard {
                        Text {
                            text: "Button Variants"
                            font.family: KitTokens.fontSans
                            font.pixelSize: KitTokens.typeHeadline
                            font.weight: Font.DemiBold
                            color: KitTokens.textPrimary
                        }
                        Row {
                            spacing: KitTokens.space2
                            Button { text: "Update & Reopen"; variant: "prominent" }
                            Button { text: "Glass Action"; variant: "glass"; backdropSource: wallpaperBackdrop }
                            Button { text: "Secondary"; variant: "secondary" }
                            Button { text: "Remove"; variant: "destructive" }
                        }
                    }
                }
            }
        }
    }

    // 3. Draggable Floating Liquid Glass Lens (drag over wallpaper & grid to test refraction!)
    Item {
        id: floatingLens
        x: rootWindow.width - 324
        y: 120
        width: 300
        height: 220

        GlassSurface {
            id: lensGlass
            anchors.fill: parent
            tier: "floating"
            radius: KitTokens.radiusPopover
            backdropSource: wallpaperBackdrop
        }

        Column {
            anchors.fill: parent
            anchors.margins: KitTokens.space4
            spacing: KitTokens.space2

            Text {
                text: "Drag Me Over The Grid"
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeTitle
                font.weight: Font.DemiBold
                color: KitTokens.textPrimary
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Real GPU squircle SDF bevel refraction, chromatic dispersion, directional specular rim, and analytical drop shadow."
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textSecondary
            }

            Item { width: 1; height: KitTokens.space2 }

            Row {
                spacing: KitTokens.space2
                Button {
                    text: "Reset Optics"
                    variant: "glass"
                    backdropSource: wallpaperBackdrop
                    onClicked: {
                        KitTokens.glassRefractionScale = 1.0;
                        KitTokens.glassDispersionScale = 1.0;
                        KitTokens.glassBlurScale = 1.0;
                        KitTokens.glassSpecularScale = 1.0;
                    }
                }
            }
        }

        DragHandler {
            target: floatingLens
            onActiveChanged: lensGlass.syncBackdropRect()
        }
        onXChanged: lensGlass.syncBackdropRect()
        onYChanged: lensGlass.syncBackdropRect()
    }

    // 4. Floating Liquid Glass Dock (22px concentric capsule)
    Item {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: KitTokens.space2
        width: dockRow.implicitWidth + KitTokens.space4
        height: 68

        GlassSurface {
            anchors.fill: parent
            tier: "floating"
            radius: KitTokens.radiusDock
            backdropSource: wallpaperBackdrop
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            spacing: KitTokens.space3

            Repeater {
                model: [
                    { name: "Files",    glyph: "▤", color: "#2F8CFF", running: true },
                    { name: "Store",    glyph: "◈", color: "#0A84FF", running: true },
                    { name: "Browser",  glyph: "◎", color: "#FF6B4A", running: false },
                    { name: "Terminal", glyph: ">_", color: "#2C2E35", running: true },
                    { name: "Settings", glyph: "⚙", color: "#8E8E93", running: false }
                ]

                Column {
                    required property var modelData
                    spacing: 4

                    Rectangle {
                        width: 48; height: 48; radius: 14
                        color: modelData.color
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.25)

                        Text {
                            anchors.centerIn: parent
                            text: modelData.glyph
                            font.family: KitTokens.fontSans
                            font.pixelSize: 18
                            font.weight: Font.Bold
                            color: "#FFFFFF"
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 4; height: 4; radius: 2
                        color: KitTokens.textPrimary
                        opacity: modelData.running ? 0.85 : 0.0
                    }
                }
            }
        }
    }
}

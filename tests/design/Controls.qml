import QtQuick
import WaveOS.Design

Item {
    id: root
    width: 360
    height: 400
    property bool open: false
    WindowFrame {
        id: frame
        anchors.fill: parent
        Item { id: workspace }
    }
    SidebarPanel {
        id: panel
        anchors.fill: parent
        visible: root.open
        backdropTint: "navy"
        showsControls: false
    }
    SidebarItem {
        id: selected
        highlighted: true
        windowActive: true
        text: "Applications"
    }
    SidebarSectionHeader {
        id: group
        text: "Locations"
    }
    SidebarToggle {
        id: button
        shown: root.open
        onToggleRequested: root.open = !root.open
    }
    SidebarResizeHandle {
        id: divider
        edge: currentWidth
        currentWidth: 100
        minimum: 70
        maximum: 150
        onResizeRequested: value => currentWidth = value
    }
    PopUpButton {
        id: picker
        menu: Menu {
            id: choicesMenu
            MenuItem { text: "One" }
            MenuItem { text: "Two" }
        }
    }
    property int activations: 0
    ActionArea {
        id: hit
        label: "Test action"
        onClicked: ++root.activations
    }
    Component.onCompleted: {
        if (workspace.parent !== frame.surfaceItem || frame.radius !== WindowMetrics.radiusFor(frame.Window.window))
            return Qt.exit(15);
        if (selected.Accessible.name !== selected.text || !selected.Accessible.selected ||
            group.focusPolicy !== Qt.TabFocus || !group.Accessible.description.includes("Expanded"))
            return Qt.exit(26);
        group.click();
        if (group.expanded || !group.Accessible.description.includes("Collapsed"))
            return Qt.exit(27);
        divider.resize(200);
        if (divider.currentWidth !== 150 || divider.width <= 0) return Qt.exit(9);
        divider.resize(0);
        if (divider.currentWidth !== 70) return Qt.exit(10);
        hit.click();
        if (activations !== 1 || hit.Accessible.name !== hit.label || hit.focusPolicy !== Qt.TabFocus)
            return Qt.exit(4);
        if (WindowMetrics.sidebarWidth(350, 540, 374) !== 166 ||
                WindowMetrics.togglePosition(240, 30) < WindowMetrics.afterControls)
            return Qt.exit(5);
        const choices = Design.accentChoices();
        if (choices.length !== 8 || Design.accentSwatch("#953d96") !== choices[1].color ||
                Design.accentSwatch("#0a84ff") !== choices[0].color)
            return Qt.exit(6);
        const contrast = Qt.application.arguments.includes("contrast");
        if (Design.increaseContrast !== contrast || (contrast && !Design.reducedTransparency))
            return Qt.exit(29);
        const partial = Qt.application.arguments.includes("partial");
        if (partial && !Qt.colorEqual(Design.accent, "#34c759"))
            return Qt.exit(28);
        const reduced = partial || Qt.application.arguments.includes("reduced");
        if (Motion.reduced !== reduced || (Motion.control === 0) !== reduced
                || (Motion.spatial === 0) !== reduced || button.glyph !== "sidebarLeft")
            return Qt.exit(1);
        button.clicked();
        if (!root.open || !button.checked || button.Accessible.name !== "Hide Sidebar")
            return Qt.exit(2);
        if (WindowMetrics.radiusFor({visibility: Window.Maximized}) !== 0 ||
                WindowMetrics.radiusFor({visibility: Window.FullScreen}) !== 0 ||
                WindowMetrics.radiusFor({visibility: Window.Windowed}) !== Tokens.windowRadius)
            return Qt.exit(21);
        if (ShellSettings.menuMode("", true) !== "always" || ShellSettings.menuMode("", false) !== "never" ||
                !ShellSettings.hidesMenu("desktop", false) || ShellSettings.hidesMenu("desktop", true) ||
                !ShellSettings.hidesMenu("fullscreen", true) || ShellSettings.hidesMenu("fullscreen", false))
            return Qt.exit(22);
        const pane = panel.glassRect;
        if (pane.x !== 0 || pane.y !== 0 || pane.width !== panel.width ||
                pane.height !== panel.height || panel.glassRadius !== Tokens.windowRadius || panel.seeThrough)
            return Qt.exit(11);
        for (const dark of [false, true]) {
            selected.dark = dark;
            const palette = selected.colors;
            for (const choice of choices) {
                const fill = palette.selectionFill(choice.color);
                if (1.05 / (palette.luminance(fill) + 0.05) < (contrast ? 7 : 4.5))
                    return Qt.exit(24);
            }
            for (const background of [palette.windowBackground, palette.textBackground]) {
                for (const ink of contrast ? [palette.labelsPrimary, palette.labelsSecondary, palette.labelsTertiary, palette.accentLabel] : [palette.labelsPrimary, palette.labelsSecondary]) {
                    const blend = (c, b) => c * ink.a + b * (1 - ink.a);
                    const mixed = Qt.rgba(blend(ink.r, background.r), blend(ink.g, background.g), blend(ink.b, background.b), 1);
                    const l1 = palette.luminance(mixed), l2 = palette.luminance(background);
                    if ((Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05) < (contrast ? 7 : 4.5))
                        return Qt.exit(25);
                }
            }
            if (!Qt.colorEqual(selected.labelColor, selected.colors.labelsPrimary) ||
                    !Qt.colorEqual(selected.background.color, selected.colors.controlFill) ||
                    selected.font.weight < Font.DemiBold)
                return Qt.exit(12);
            selected.accentSelection = true;
            if (!Qt.colorEqual(selected.labelColor, selected.colors.labelsWhite) ||
                    !Qt.colorEqual(selected.background.color, selected.colors.selectedBackground))
                return Qt.exit(13);
            selected.windowActive = false;
            if (selected.accented || !Qt.colorEqual(selected.background.color, selected.colors.controlFill))
                return Qt.exit(14);
            selected.accentSelection = false;
            selected.windowActive = true;
        }
        button.LayoutMirroring.enabled = true;
        if (button.glyph !== "sidebarRight") return Qt.exit(7);
        button.side = "left";
        if (button.glyph !== "sidebarLeft") return Qt.exit(8);
        button.LayoutMirroring.enabled = false;
        button.side = "right";
        button.clicked();
        if (root.open || button.checked || button.glyph !== "sidebarRight")
            return Qt.exit(3);
        if (Qt.application.arguments.includes("custom")) {
            if (!Qt.colorEqual(Design.highlightColor, "#ff2d55") ||
                    !Qt.colorEqual(Design.folderColor, "#34c759") ||
                    !Qt.colorEqual(Tokens.lightColors.textSelection, Qt.rgba(1, 45/255, 85/255, 0.25)))
                return Qt.exit(15);
        } else if (Design.highlightColor.a || Design.folderColor.a) {
            return Qt.exit(16);
        }
        choicesMenu.woken = true;
        picker.toolbar = true;
        choicesMenu.aboutToShow();
        if (choicesMenu.woken || !choicesMenu.enter)
            return Qt.exit(26);
        picker.toolbar = false;
        choicesMenu.aboutToShow();
        if (choicesMenu.enter || choicesMenu.exit)
            return Qt.exit(27);
        console.log("OK sidebar and motion", reduced);
        Qt.quit();
    }
}

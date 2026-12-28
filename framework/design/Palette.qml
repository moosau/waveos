// WaveOS Liquid Glass palette. Originally generated from the WaveOS design kit; retuned
// for WaveOS's design system (packages/waveos-kit/qml/KitTokens.qml) while keeping
// every colour name the WaveOS.Design controls and containers refer to.
import QtQuick
import WaveOS.Design

// Every colour of the kit, for one appearance. Tokens has one of these for Light and
// one for Dark; a control takes the one its `dark` says.
QtObject {
    // Which appearance this is.
    property bool dark: false
    // The accent the user chose, or transparent for the system's own.
    property color chosenAccent: "transparent"

    // WaveOS accent presets. The active choice reaches `accent`/`accentLabel`
    // through chosenAccent, supplied by Design from WaveOS's prefs.json.
    readonly property color accentsBlue: dark ? "#ff0a84ff" : "#ff007aff"
    readonly property color accentsBrown: dark ? "#ffb78a66" : "#ffa2845e"
    readonly property color accentsCyan: dark ? "#ff3cd3fe" : "#ff00a8cc"
    readonly property color accentsGreen: dark ? "#ff30d158" : "#ff28cd41"
    readonly property color accentsIndigo: dark ? "#ff5e5ce6" : "#ff5856d6"
    readonly property color accentsMint: dark ? "#ff63e6e2" : "#ff00c7be"
    readonly property color accentsOrange: dark ? "#ffff9f0a" : "#ffff9500"
    readonly property color accentsPink: dark ? "#ffff375f" : "#ffff2d55"
    readonly property color accentsPurple: dark ? "#ffbf5af2" : "#ffaf52de"
    readonly property color accentsRed: dark ? "#ffff453a" : "#ffff3b30"
    readonly property color accentsTeal: dark ? "#ff40cbe0" : "#ff30b0c7"
    readonly property color accentsVibrantBlue: dark ? "#ff0a84ff" : "#ff007aff"
    readonly property color accentsVibrantBrown: dark ? "#ffc29672" : "#ffa2845e"
    readonly property color accentsVibrantCyan: dark ? "#ff5adcfc" : "#ff00b8dd"
    readonly property color accentsVibrantGreen: dark ? "#ff30d158" : "#ff28cd41"
    readonly property color accentsVibrantIndigo: dark ? "#ff6e6ce8" : "#ff5e5ce6"
    readonly property color accentsVibrantMint: dark ? "#ff6ee8e3" : "#ff00cfc4"
    readonly property color accentsVibrantOrange: dark ? "#ffff9f0a" : "#ffff9500"
    readonly property color accentsVibrantPink: dark ? "#ffff375f" : "#ffff2d55"
    readonly property color accentsVibrantPurple: dark ? "#ffbf5af2" : "#ffaf52de"
    readonly property color accentsVibrantRed: dark ? "#ffff453a" : "#ffff3b30"
    readonly property color accentsVibrantTeal: dark ? "#ff4ad4e8" : "#ff30b0c7"
    readonly property color accentsVibrantYellow: dark ? "#ffffd60a" : "#ffffcc00"
    readonly property color accentsYellow: dark ? "#ffffd60a" : "#ffffcc00"

    // Neutral control fills: black in Light, white in Dark, at the opacity the look
    // layers give them (5.5–8.5% at rest, ~14% pressed).
    readonly property color controlFill: dark ? "#ffffffff" : "#ff000000"
    readonly property color controlShade: "#ff000000"
    readonly property color controlsDestructiveRed: dark ? "#ffff453a" : "#ffff3b30"
    readonly property color controlsTint: dark ? "#ff0a84ff" : "#ff007aff"
    readonly property color edge: dark ? Qt.rgba(1, 1, 1, 0.20) : "#ffffffff"
    readonly property color fieldFill: dark ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(0, 0, 0, 0.055)
    readonly property color fillsOpaquePrimary: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color fillsOpaqueQuaternary: dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.03)
    readonly property color fillsOpaqueQuinary: dark ? Qt.rgba(1, 1, 1, 0.012) : Qt.rgba(0, 0, 0, 0.012)
    readonly property color fillsOpaqueSecondary: dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.07)
    readonly property color fillsOpaqueTertiary: dark ? Qt.rgba(1, 1, 1, 0.045) : Qt.rgba(0, 0, 0, 0.045)
    readonly property color fillsVibrantPrimary: dark ? "#ff3a3b40" : "#ffe5e5ea"
    readonly property color fillsVibrantQuaternary: dark ? "#ff24252a" : "#f7f7f9"
    readonly property color fillsVibrantQuinary: dark ? "#ff1f2024" : "#fffbfbfd"
    readonly property color fillsVibrantSecondary: dark ? "#ff303138" : "#ffe8e8ed"
    readonly property color fillsVibrantSecondaryAlpha: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.09)
    readonly property color fillsVibrantTertiary: dark ? "#ff2a2b30" : "#fff0f0f3"

    // Liquid Glass tints: light frosted milk (246,247,250) and dark frosted slate
    // (32,34,40), translucent enough for KWin's backdrop blur to show through.
    readonly property color glassLarge: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.70) : "#ccfafafa"
    readonly property color glassMedium: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.66) : "#abf5f5f5"
    readonly property color glassSmall: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.62) : "#80ffffff"

    readonly property color glyphBlack: dark ? "#fff5f5f7" : "#ff1d1d1f"
    readonly property color glyphsNeutralDisabled: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.30)
                                                        : Qt.rgba(29/255, 29/255, 31/255, 0.30)
    readonly property color glyphsNeutralIdle: dark ? "#fff5f5f7" : "#ff1d1d1f"
    readonly property color glyphsPrimaryDisabled: Qt.rgba(1, 1, 1, 0.55)
    readonly property color glyphsPrimaryIdle: "#ffffffff"
    readonly property color graysBlack: "#ff000000"
    readonly property color graysGray: dark ? "#ff98989d" : "#ff8e8e93"
    readonly property color graysWhite: "#ffffffff"
    readonly property color helpButtonFill: dark ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(0, 0, 0, 0.055)

    // Text hierarchy: #1D1D1F / #F5F5F7 at full, 68% and 42%.
    readonly property color labelsPrimary: Design.increaseContrast ? controlFill : dark ? "#fff5f5f7" : "#ff1d1d1f"
    readonly property color labelsQuaternary: Design.increaseContrast ? labelsTertiary : dark ? Qt.rgba(245/255, 245/255, 247/255, 0.22)
                                                   : Qt.rgba(29/255, 29/255, 31/255, 0.22)
    readonly property color labelsQuinary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.10)
                                                : Qt.rgba(29/255, 29/255, 31/255, 0.10)
    readonly property color labelsSecondary: Design.increaseContrast ? (dark ? "#eeeeee" : "#222222") : dark ? Qt.rgba(245/255, 245/255, 247/255, 0.68)
                                                  : Qt.rgba(29/255, 29/255, 31/255, 0.68)
    readonly property color labelsSeximal: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.05)
                                                : Qt.rgba(29/255, 29/255, 31/255, 0.05)
    readonly property color labelsTertiary: Design.increaseContrast ? (dark ? "#cccccc" : "#393939") : dark ? Qt.rgba(245/255, 245/255, 247/255, 0.42)
                                                 : Qt.rgba(29/255, 29/255, 31/255, 0.42)
    readonly property color labelsVibrantPrimary: dark ? "#fff5f5f7" : "#ff1d1d1f"
    readonly property color labelsVibrantPrimaryAlpha: dark ? "#e6f5f5f7" : "#e61d1d1f"
    readonly property color labelsVibrantQuaternary: dark ? "#ff5c5d63" : "#ffc7c7cc"
    readonly property color labelsVibrantQuinary: dark ? "#ff3a3b40" : "#ffe5e5ea"
    readonly property color labelsVibrantSecondary: dark ? "#ffa1a1a6" : "#ff6e6e73"
    readonly property color labelsVibrantSecondaryAlpha: dark ? "#adf5f5f7" : "#ad1d1d1f"
    readonly property color labelsVibrantTertiary: dark ? "#ff6e6e73" : "#ffa1a1a6"
    readonly property color labelsVibrantTertiaryAlpha: dark ? "#6bf5f5f7" : "#6b1d1d1f"
    readonly property color labelsWhite: "#ffffffff"

    // Frosted materials (menus, tooltips, popovers) for both appearances.
    readonly property color materialMedium: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.62)
                                                 : Qt.rgba(246/255, 247/255, 250/255, 0.62)
    readonly property color materialThick: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.74)
                                                : Qt.rgba(246/255, 247/255, 250/255, 0.72)
    readonly property color materialThin: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.50)
                                               : Qt.rgba(246/255, 247/255, 250/255, 0.50)
    readonly property color materialUltraThick: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.86)
                                                    : Qt.rgba(246/255, 247/255, 250/255, 0.86)
    readonly property color materialUltraThin: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.36)
                                                    : Qt.rgba(246/255, 247/255, 250/255, 0.36)
    readonly property color popoverFill: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.70) : "#b2ffffff"
    readonly property color separatorVibrant: Design.increaseContrast ? borderHairline : dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color sidebarGlass: dark ? "#d0222329" : "#d9f3f2f5"
    readonly property color sidebarGlassInactive: dark ? "#292a30" : "#f1f1f2"
    readonly property color switchMark: dark ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(0, 0, 0, 0.24)
    readonly property color textBackground: dark ? "#ff232428" : "#ffffffff"
    readonly property color textVibrantPrimary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.68)
                                                     : Qt.rgba(29/255, 29/255, 31/255, 0.68)
    readonly property color toolbarGlass: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.62) : "#80ffffff"
    readonly property color toolbarSymbol: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.86)
                                                : Qt.rgba(29/255, 29/255, 31/255, 0.82)
    readonly property color windowBackground: dark ? "#ff1c1d20" : "#fff5f5f7"

    // Window control traffic lights.
    readonly property color windowControlClose: "#ffff5f57"
    readonly property color windowControlCloseRim: "#ffe0443e"
    readonly property color windowControlInactive: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14)
    readonly property color windowControlInactiveRim: dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.20)
    readonly property color windowControlMinimize: "#fffebc2e"
    readonly property color windowControlMinimizeRim: "#ffdea123"
    readonly property color windowControlZoom: "#ff28c840"
    readonly property color windowControlZoomRim: "#ff1dad2b"
    readonly property color windowTitle: Design.increaseContrast ? labelsPrimary : dark ? Qt.rgba(245/255, 245/255, 247/255, 0.82)
                                              : Qt.rgba(29/255, 29/255, 31/255, 0.78)
    readonly property color windowRim: Design.increaseContrast ? borderHairline : dark ? Qt.rgba(1, 1, 1, 0.13) : "#00000000"

    // ---- WaveOS semantic additions ------------------------------------------------------
    readonly property color bgWindow: windowBackground
    readonly property color bgContent: textBackground
    readonly property color bgGrouped: dark ? "#ff18191c" : "#ffefeff2"
    // Grouped settings/content cards: calm opaque canvas inside the window.
    readonly property color groupFill: dark ? "#ff232428" : "#ffffffff"
    readonly property color borderHairline: Design.increaseContrast ? (dark ? "#ababab" : "#555555") : dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color borderSpecular: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color textPrimary: labelsPrimary
    readonly property color textSecondary: labelsSecondary
    readonly property color textTertiary: labelsTertiary

    // The accent: what the user chose, or the system's blue. Fills (a coloured button, a
    // switch that is on) take `accent`; text and glyphs drawn in it take `accentLabel`.
    readonly property color accent: chosenAccent.a > 0 ? chosenAccent : controlsTint
    readonly property color accentLabel: Design.increaseContrast ? (dark ? "#9ad4ff" : "#003e86") : chosenAccent.a > 0 ? chosenAccent : accentsBlue
    // Keep the chosen hue for filled selections while preserving contrast
    // against white labels, including yellow and mint accent presets.
    function luminance(ink: color): real {
        const channel = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
        return 0.2126 * channel(ink.r) + 0.7152 * channel(ink.g) + 0.0722 * channel(ink.b);
    }
    function selectionFill(ink: color): color {
        const limit = 1.05 / (Design.increaseContrast ? 7.1 : 4.55) - 0.05;
        if (luminance(ink) <= limit && ink.a === 1)
            return ink;
        let low = 0, high = 1;
        for (let i = 0; i < 10; ++i) {
            const k = (low + high) / 2;
            if (luminance(Qt.rgba(ink.r * k, ink.g * k, ink.b * k, 1)) > limit)
                high = k;
            else
                low = k;
        }
        return Qt.rgba(ink.r * low, ink.g * low, ink.b * low, 1);
    }
    readonly property color selectedBackground: selectionFill(accent)
    readonly property color textSelection: {
        const ink = Design.highlightColor.a > 0 ? Design.highlightColor : accent;
        return Qt.rgba(ink.r, ink.g, ink.b, dark ? 0.38 : 0.25);
    }
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.22 : 0.14)
}

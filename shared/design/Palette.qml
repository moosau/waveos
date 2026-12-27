// WaveOS Liquid Glass palette. Originally generated from the WaveOS design kit; retuned
// for WaveOS's design system (packages/waveos-kit/qml/KitTokens.qml) while keeping
// every colour name the WaveOS.Design controls and containers refer to.
import QtQuick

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
    readonly property color labelsPrimary: dark ? "#fff5f5f7" : "#ff1d1d1f"
    readonly property color labelsQuaternary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.22)
                                                   : Qt.rgba(29/255, 29/255, 31/255, 0.22)
    readonly property color labelsQuinary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.10)
                                                : Qt.rgba(29/255, 29/255, 31/255, 0.10)
    readonly property color labelsSecondary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.68)
                                                  : Qt.rgba(29/255, 29/255, 31/255, 0.68)
    readonly property color labelsSeximal: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.05)
                                                : Qt.rgba(29/255, 29/255, 31/255, 0.05)
    readonly property color labelsTertiary: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.42)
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
    readonly property color separatorVibrant: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color sidebarGlass: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.70) : "#e6fefefe"
    readonly property color sidebarGlassInactive: dark ? Qt.rgba(32/255, 34/255, 40/255, 0.92) : "#fff5f5f5"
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
    readonly property color windowTitle: dark ? Qt.rgba(245/255, 245/255, 247/255, 0.82)
                                              : Qt.rgba(29/255, 29/255, 31/255, 0.78)
    readonly property color windowRim: dark ? Qt.rgba(1, 1, 1, 0.13) : "#00000000"

    // ---- WaveOS semantic additions ------------------------------------------------------
    readonly property color bgWindow: windowBackground
    readonly property color bgContent: textBackground
    readonly property color bgGrouped: dark ? "#ff18191c" : "#ffefeff2"
    // Grouped settings/content cards: calm opaque canvas inside the window.
    readonly property color groupFill: dark ? "#ff232428" : "#ffffffff"
    readonly property color borderHairline: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color borderSpecular: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color textPrimary: labelsPrimary
    readonly property color textSecondary: labelsSecondary
    readonly property color textTertiary: labelsTertiary

    // The accent: what the user chose, or the system's blue. Fills (a coloured button, a
    // switch that is on) take `accent`; text and glyphs drawn in it take `accentLabel`.
    readonly property color accent: chosenAccent.a > 0 ? chosenAccent : controlsTint
    readonly property color accentLabel: chosenAccent.a > 0 ? chosenAccent : accentsBlue
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.22 : 0.14)

    // ---- Cutefish semantic tokens -------------------------------------------------------
    // Ported from cutefish-toolkit/src/ui/toolkit_colors.cpp and theme.cpp
    // (Copyright 2026 Reion Wong, BSD-3-Clause; see NOTICE).
    function cfAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    readonly property color cfBackground: dark ? "#ff1c1c1d" : "#fff5f6fa"
    readonly property color cfSecondBackground: dark ? "#ff2c2c2d" : "#ffffffff"
    readonly property color cfAlternateBackground: dark ? "#ff3c3c3d" : "#fff2f4f5"
    readonly property color cfText: dark ? "#ffffffff" : "#ff323238"
    readonly property color cfDisabledText: dark ? "#ff888888" : "#ff64646e"
    readonly property color cfHighlight: chosenAccent.a > 0 ? chosenAccent : "#ff1a76ff"
    readonly property color cfHighlightedText: "#ffffffff"
    readonly property color cfAccentBlue: "#ff1a76ff"
    readonly property color cfAccentRed: "#ffff5c6d"
    readonly property color cfAccentGreen: "#ff35bf56"
    readonly property color cfAccentPurple: "#ff8266ff"
    readonly property color cfAccentPink: "#ffca64ac"
    readonly property color cfAccentOrange: "#fffea042"
    readonly property color cfAccentGrey: "#ff4f596b"
    readonly property var cfAccents: [cfAccentBlue, cfAccentRed, cfAccentGreen, cfAccentPurple,
                                      cfAccentPink, cfAccentOrange, cfAccentGrey]
    readonly property color cfDestructiveAction: dark ? "#ffff453a" : "#ffd92d20"
    readonly property color cfSeparator: cfAlpha(cfDisabledText, dark ? 0.3 : 0.1)
    readonly property color cfHeaderSeparator: cfAlpha(cfText, dark ? 0.12 : 0.08)
    readonly property color cfItemPressed: cfAlpha(cfText, dark ? 0.05 : 0.1)
    readonly property color cfTranslucentWindowBackground: cfAlpha(cfBackground, dark ? 0.85 : 0.8)
    readonly property color cfTranslucentWindowBackgroundInactive: cfAlpha(cfBackground, dark ? 0.92 : 0.9)
    readonly property color cfButtonBackground: cfAlternateBackground
    readonly property color cfButtonBackgroundHovered: dark ? Qt.lighter(cfButtonBackground, 1.2) : Qt.darker(cfButtonBackground, 1.1)
    readonly property color cfButtonBackgroundPressed: dark ? Qt.lighter(cfButtonBackground, 1.2) : Qt.darker(cfButtonBackground, 1.2)
    readonly property color cfButtonFocusRing: cfAlpha(cfHighlight, 0.5)
    readonly property color cfComboBoxBackground: cfAlternateBackground
    readonly property color cfComboBoxBackgroundPressed: dark ? Qt.lighter(cfComboBoxBackground, 1.1) : Qt.darker(cfComboBoxBackground, 1.2)
    readonly property color cfComboBoxFocusBorder: cfHighlight
    readonly property color cfRowComboBoxHovered: cfAlpha(cfText, dark ? 0.08 : 0.06)
    readonly property color cfRowComboBoxOpen: cfAlpha(cfText, dark ? 0.12 : 0.1)
    readonly property color cfToggleBackground: cfSecondBackground
    readonly property color cfToggleBackgroundChecked: cfHighlight
    readonly property color cfToggleBorder: cfAlpha(cfText, dark ? 0.28 : 0.2)
    readonly property color cfToggleBorderChecked: Qt.darker(cfHighlight, 1.12)
    readonly property color cfToggleFocusRing: cfAlpha(cfHighlight, 0.35)
    readonly property color cfCheckBoxInnerEdge: cfAlpha("#ffffff", 0.06)
    readonly property color cfCheckBoxInnerEdgeChecked: cfAlpha("#ffffff", 0.18)
    readonly property color cfToggleMark: cfHighlightedText
    readonly property color cfSwitchTrack: cfAlpha(cfText, 0.2)
    readonly property color cfSwitchTrackOn: cfHighlight
    readonly property color cfSwitchHandle: "#ffffffff"
    readonly property color cfSliderTrack: dark ? cfAlpha("#ffffff", 0.3) : cfAlpha("#000000", 0.1)
    readonly property color cfSliderTrackFilled: cfHighlight
    readonly property color cfSliderTickMark: dark ? cfAlpha("#ffffff", 0.55) : cfAlpha("#000000", 0.35)
    readonly property color cfSliderHandle: "#ffffffff"
    readonly property color cfSliderHandlePressed: "#fffafafa"
    readonly property color cfSliderHandleBorder: cfAlpha("#000000", 0.04)
    readonly property color cfSliderHandleShadow: cfAlpha("#000000", 0.1)
    readonly property color cfSliderHandleShadowPressed: cfAlpha("#000000", 0.15)
    readonly property color cfSegmentedControlTrack: dark ? cfAlpha("#ffffff", 0.06) : cfAlpha("#000000", 0.04)
    readonly property color cfSegmentedControlPlate: dark ? Qt.lighter(cfSecondBackground, 2.0) : cfSecondBackground
    readonly property color cfSegmentedControlPlateShadow: cfAlpha("#000000", dark ? 0.18 : 0.12)
    readonly property color cfSegmentedControlTextPressed: cfAlpha(cfText, 0.5)
    readonly property color cfSegmentedTabBackground: cfAlternateBackground
    readonly property color cfSegmentedTabPlateShadow: dark ? cfAlpha("#000000", 0.11) : "transparent"
    readonly property color cfScrollBarThumb: dark ? "#ff8e8e8e" : "#ff999999"
    readonly property color cfScrollBarThumbDragging: dark ? "#ff777777" : "#ff808080"
    readonly property color cfTextFieldPlaceholder: cfAlpha(cfText, 0.4)
    readonly property color cfTextFieldFocusRing: cfAlpha(cfHighlight, 0.25)
    readonly property color cfRoundButtonHovered: cfAlpha(cfText, dark ? 0.12 : 0.11)
    readonly property color cfRoundButtonPressed: cfAlpha(cfText, dark ? 0.06 : 0.21)
    readonly property color cfHeaderButtonTint: dark ? "#ffffffff" : "#ff323238"
    readonly property color cfAlertBackground: dark ? "#ff343434" : cfSecondBackground
    readonly property color cfAlertText: cfAlpha(dark ? "#ffffff" : "#000000", 0.847)
    readonly property color cfDialogButtonBackground: cfAlpha(dark ? "#ffffff" : "#000000", 0.0756)
    readonly property color cfDialogButtonBackgroundPressed: cfAlpha(dark ? "#ffffff" : "#000000", 0.165)
    readonly property color cfDialogButtonProminentText: "#ffffffff"
    readonly property color cfDialogButtonDestructiveText: "#ffffffff"
    readonly property color cfDialogButtonDestructiveBackground: dark ? "#ffec544c" : "#ffeb4c46"
    readonly property color cfDialogButtonFocusRing: cfAlpha(cfHighlight, 0.3)
    readonly property color cfMenuHighlight: cfAlpha(cfHighlight, dark ? 0.82 : 0.9)
    readonly property color cfMenuSeparator: dark ? cfAlpha("#ffffff", 0.14) : cfAlpha("#000000", 0.1)
    readonly property color cfMenuDisabledText: cfAlpha(cfText, 0.4)
    readonly property color cfMenuShortcutText: cfAlpha(cfText, 0.5)
    readonly property color cfMenuArrow: dark ? cfText : cfDisabledText
    readonly property color cfMenuArrowDisabled: dark ? cfMenuDisabledText : cfDisabledText
    readonly property color cfMenuScrollIndicator: dark ? cfAlpha("#ffffff", 0.35) : cfAlpha("#000000", 0.25)
    readonly property color cfWindowTabBarTrack: dark ? cfAlpha("#ffffff", 0.06) : cfAlpha("#000000", 0.045)
    readonly property color cfWindowTabBarSelected: cfAlpha("#ffffff", dark ? 0.13 : 0.8)
    readonly property color cfWindowTabBarSelectedEdge: dark ? "transparent" : "#0f000000"
    readonly property color cfToolTipBackground: cfAlpha(cfSecondBackground, 0.95)
    readonly property color cfToolTipShadow: cfAlpha("#000000", 0.15)
    readonly property color cfToastShadow: cfAlpha("#000000", 0.14)
}

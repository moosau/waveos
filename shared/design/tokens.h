// GENERATED FILE: do not edit. Written by shared/design/tokens/build.py from the WaveOS
// design kit in Figma, decoded into tokens.json and components.json
// (source: WaveOS design kit (canvas.fig, fig-kiwi)).
// Change build.py, or the kit, and run it again.
#pragma once

#include <array>
#include <cstdint>
#include <string_view>

// The design system's values for C++: the same as Tokens.qml. Colours are 0xAARRGGBB,
// which is a QRgb: QColor::fromRgba(colour.light).
namespace WaveOS::Design
{

struct ColorPair {
    std::uint32_t light;
    std::uint32_t dark;
    constexpr std::uint32_t operator()(bool dark) const { return dark ? this->dark : light; }
};

// The order of Design.ControlSize in QML; index the per-size arrays with it.
enum class ControlSize : int { Mini, Small, Medium, Large, XL };
constexpr int sizeIndex(ControlSize size) { return static_cast<int>(size); }

struct TextStyle {
    double size;
    int weight;
    double lineHeight;
    double tracking;
};

struct Shadow {
    double x;
    double y;
    double blur;
    double spread;
    std::uint32_t color;
    bool inner;
};

// A layer of a control's backing: what colour it is (Fill is black in Light and white
// in Dark, Shade is black in both) and how opaque.
enum class Layer : int { Fill, Shade, Accent, Destructive };
struct BezelLayer {
    Layer layer;
    double opacity;
};

// A palette colour at an opacity of its own: how the second set's and the
// containers' tables give a colour (Tokens.qml's [name, opacity]).
struct Tint {
    const ColorPair *color;
    double opacity;
    constexpr std::uint32_t operator()(bool dark) const
    {
        const std::uint32_t c = (*color)(dark);
        const auto a = static_cast<std::uint32_t>(((c >> 24) & 0xFF) * opacity + 0.5);
        return (a << 24) | (c & 0xFFFFFF);
    }
};

struct GradientStop {
    double position;
    std::uint32_t color;
};

// How a control looks in one state; see Tokens.qml for the keys. Unused fields are
// empty: a push button has no glyph, a checkbox no knob.
struct ControlLook {
    std::string_view key;
    std::array<BezelLayer, 2> bezel;
    int bezelLayers;
    double bezelOpacity;
    const ColorPair *label;
    double labelOpacity;
    std::string_view glyph;
    const ColorPair *glyphColor;
    double glyphOpacity;
    std::uint32_t knobFill;
    bool knobGlass;
    double knobOpacity;
    bool trailing;
    std::string_view mark;
    const ColorPair *markColor;
    double markOpacity;
};

// Colours. Where the kit gives none (accent and destructive red in Dark, the control
// fills, the switch's marks, the dark window), WAVEOS_ADDITIONS in build.py does; where
// WaveOS draws a kit colour otherwise (the accent, the quinary fill, Dark's gray),
// MEASURED does. The accent the user chose goes where controlsTint (fills,
// Layer::Accent) and accentsBlue (text and glyphs) are: a look that names either means
// the accent.
inline constexpr ColorPair accentsBlue{0xFF0088FF, 0xFF0091FF};
inline constexpr ColorPair accentsBrown{0xFFAC7F5E, 0xFFB78A66};
inline constexpr ColorPair accentsCyan{0xFF00C0E8, 0xFF3CD3FE};
inline constexpr ColorPair accentsGreen{0xFF34C759, 0xFF30D158};
inline constexpr ColorPair accentsIndigo{0xFF6155F5, 0xFF6D7CFF};
inline constexpr ColorPair accentsMint{0xFF00C8B3, 0xFF00DAC3};
inline constexpr ColorPair accentsOrange{0xFFFF8D28, 0xFFFF9230};
inline constexpr ColorPair accentsPink{0xFFFF2D55, 0xFFFF375F};
inline constexpr ColorPair accentsPurple{0xFFCB30E0, 0xFFDB34F2};
inline constexpr ColorPair accentsRed{0xFFFF383C, 0xFFFF4245};
inline constexpr ColorPair accentsTeal{0xFF00C3D0, 0xFF00D2E0};
inline constexpr ColorPair accentsVibrantBlue{0xFF0078F0, 0xFF0A99FF};
inline constexpr ColorPair accentsVibrantBrown{0xFF9E7354, 0xFFC29672};
inline constexpr ColorPair accentsVibrantCyan{0xFF00ABCF, 0xFF47D8FC};
inline constexpr ColorPair accentsVibrantGreen{0xFF26BF4D, 0xFF3BDB63};
inline constexpr ColorPair accentsVibrantIndigo{0xFF5C50E6, 0xFF7163FF};
inline constexpr ColorPair accentsVibrantMint{0xFF00BDA9, 0xFF2DE0CD};
inline constexpr ColorPair accentsVibrantOrange{0xFFF58625, 0xFFFF9E33};
inline constexpr ColorPair accentsVibrantPink{0xFFF5234B, 0xFFFF4169};
inline constexpr ColorPair accentsVibrantPurple{0xFFB72BC9, 0xFFE647FC};
inline constexpr ColorPair accentsVibrantRed{0xFFF52F32, 0xFFFF4747};
inline constexpr ColorPair accentsVibrantTeal{0xFF00B3BF, 0xFF2DD7E0};
inline constexpr ColorPair accentsVibrantYellow{0xFFF5C200, 0xFFFFE014};
inline constexpr ColorPair accentsYellow{0xFFFFCC00, 0xFFFFD600};
inline constexpr ColorPair controlFill{0xFF000000, 0xFFFFFFFF};
inline constexpr ColorPair controlShade{0xFF000000, 0xFF000000};
inline constexpr ColorPair controlsDestructiveRed{0xFFFF383C, 0xFFFF4245};
inline constexpr ColorPair controlsTint{0xFF007AFF, 0xFF007AFF};
inline constexpr ColorPair edge{0xFFFFFFFF, 0xFF3A3A3C};
inline constexpr ColorPair fieldFill{0xFFFFFFFF, 0x0DFFFFFF};
inline constexpr ColorPair fillsOpaquePrimary{0x1A000000, 0x1AFFFFFF};
inline constexpr ColorPair fillsOpaqueQuaternary{0x08000000, 0x08FFFFFF};
inline constexpr ColorPair fillsOpaqueQuinary{0x02000000, 0x02FFFFFF};
inline constexpr ColorPair fillsOpaqueSecondary{0x14000000, 0x14FFFFFF};
inline constexpr ColorPair fillsOpaqueTertiary{0x0D000000, 0x0DFFFFFF};
inline constexpr ColorPair fillsVibrantPrimary{0xFFD9D9D9, 0xFF242424};
inline constexpr ColorPair fillsVibrantQuaternary{0xFFF7F7F7, 0xFF090909};
inline constexpr ColorPair fillsVibrantQuinary{0xFFFBFBFB, 0xFF070707};
inline constexpr ColorPair fillsVibrantSecondary{0xFFE6E6E6, 0xFF141414};
inline constexpr ColorPair fillsVibrantSecondaryAlpha{0x19000000, 0x14FFFFFF};
inline constexpr ColorPair fillsVibrantTertiary{0xFFF2F2F2, 0xFF0D0D0D};
inline constexpr ColorPair glassLarge{0xCCFAFAFA, 0x92090909};
inline constexpr ColorPair glassMedium{0xABF5F5F5, 0x740C0C0C};
inline constexpr ColorPair glassSmall{0x80FFFFFF, 0x6B181818};
inline constexpr ColorPair glyphBlack{0xFF000000, 0xFFFFFFFF};
inline constexpr ColorPair glyphsNeutralDisabled{0xFFBFBFBF, 0xFF404040};
inline constexpr ColorPair glyphsNeutralIdle{0xFF1A1A1A, 0xFFF5F5F5};
inline constexpr ColorPair glyphsPrimaryDisabled{0x80FFFFFF, 0x80FFFFFF};
inline constexpr ColorPair glyphsPrimaryIdle{0xFFFFFFFF, 0xFFFFFFFF};
inline constexpr ColorPair graysBlack{0xFF000000, 0xFF000000};
inline constexpr ColorPair graysGray{0xFF8E8E93, 0xFF98989D};
inline constexpr ColorPair graysWhite{0xFFFFFFFF, 0xFFFFFFFF};
inline constexpr ColorPair helpButtonFill{0x13000000, 0x13FFFFFF};
inline constexpr ColorPair labelsPrimary{0xD9000000, 0xD9FFFFFF};
inline constexpr ColorPair labelsQuaternary{0x1A000000, 0x1AFFFFFF};
inline constexpr ColorPair labelsQuinary{0x0D000000, 0x0DFFFFFF};
inline constexpr ColorPair labelsSecondary{0x80000000, 0x8CFFFFFF};
inline constexpr ColorPair labelsSeximal{0x08000000, 0x08FFFFFF};
inline constexpr ColorPair labelsTertiary{0x40000000, 0x40FFFFFF};
inline constexpr ColorPair labelsVibrantPrimary{0xFF1A1A1A, 0xFFF5F5F5};
inline constexpr ColorPair labelsVibrantPrimaryAlpha{0xE5000000, 0xF5FFFFFF};
inline constexpr ColorPair labelsVibrantQuaternary{0xFFD9D9D9, 0xFF262626};
inline constexpr ColorPair labelsVibrantQuinary{0xFFE6E6E6, 0xFF111111};
inline constexpr ColorPair labelsVibrantSecondary{0xFF727272, 0xFF8A8A8A};
inline constexpr ColorPair labelsVibrantSecondaryAlpha{0x8D000000, 0x8AFFFFFF};
inline constexpr ColorPair labelsVibrantTertiary{0xFFBFBFBF, 0xFF404040};
inline constexpr ColorPair labelsVibrantTertiaryAlpha{0x40000000, 0x40FFFFFF};
inline constexpr ColorPair labelsWhite{0xFFFFFFFF, 0xFFFFFFFF};
inline constexpr ColorPair materialMedium{0x99F6F6F6, 0x99282828};
inline constexpr ColorPair materialThick{0xB8F6F6F6, 0xB2282828};
inline constexpr ColorPair materialThin{0x7AF6F6F6, 0x80282828};
inline constexpr ColorPair materialUltraThick{0xD6F6F6F6, 0xCC282828};
inline constexpr ColorPair materialUltraThin{0x5CF6F6F6, 0x66282828};
inline constexpr ColorPair popoverFill{0xB2FFFFFF, 0x740C0C0C};
inline constexpr ColorPair separatorVibrant{0x4A3C3C43, 0xFF404042};
inline constexpr ColorPair sidebarGlass{0xE6FEFEFE, 0xF2242424};
inline constexpr ColorPair sidebarGlassInactive{0xFFF5F5F5, 0xFF2B2C2E};
inline constexpr ColorPair switchMark{0xFFC6C6C6, 0x41FFFFFF};
inline constexpr ColorPair textBackground{0xFFFFFFFF, 0xFF1E1E1E};
inline constexpr ColorPair textVibrantPrimary{0xFF4D4D4D, 0xFFE5E5E5};
inline constexpr ColorPair toolbarGlass{0x80FFFFFF, 0x12FFFFFF};
inline constexpr ColorPair toolbarSymbol{0xBF000000, 0xF5FFFFFF};
inline constexpr ColorPair windowBackground{0xFFFFFFFF, 0xFF2C2E30};
inline constexpr ColorPair windowControlClose{0xFFFE5054, 0xFFFE5054};
inline constexpr ColorPair windowControlCloseRim{0xFFE4252C, 0xFFE4252C};
inline constexpr ColorPair windowControlInactive{0xFFDCDCDC, 0xFF4F5153};
inline constexpr ColorPair windowControlInactiveRim{0xFFD2D2D2, 0xFF5A5C5D};
inline constexpr ColorPair windowControlMinimize{0xFFF9BF00, 0xFFF9BF00};
inline constexpr ColorPair windowControlMinimizeRim{0xFFF0B300, 0xFFF0B300};
inline constexpr ColorPair windowControlZoom{0xFF2EBE4E, 0xFF2EBE4E};
inline constexpr ColorPair windowControlZoomRim{0xFF09AA33, 0xFF09AA33};
inline constexpr ColorPair windowRim{0x00000000, 0xFF525455};
inline constexpr ColorPair windowTitle{0xB3000000, 0xD9FFFFFF};

// Measurements, one per ControlSize.
inline constexpr std::array<double, 5> arrowButtonFontSize{11, 13, 13, 13, 13};
inline constexpr std::array<double, 5> buttonPaddingHorizontal{7, 10, 16, 16, 16};
inline constexpr std::array<double, 5> buttonRadius{4, 5, 6, 1000, 1000};
inline constexpr std::array<double, 5> checkboxesHeightCheckmark{7.55, 8.93, 8.93, 11.3, 11.3};
inline constexpr std::array<double, 5> checkboxesRadius{3.5, 4.5, 5.5, 6.5, 6.5};
inline constexpr std::array<double, 5> checkboxesWidth{12, 14, 16, 18, 18};
inline constexpr std::array<double, 5> checkboxesWidthCheckmark{7.78, 9.31, 9.31, 11.72, 11.72};
inline constexpr std::array<double, 5> comboButtonFontSizeChevron{9, 10, 11, 12.5, 13};
inline constexpr std::array<double, 5> comboButtonInset{2, 2, 2, 2, 3};
inline constexpr std::array<double, 5> comboButtonRadiusButton{2.5, 3.5, 4.5, 5.5, 6.5};
inline constexpr std::array<double, 5> comboButtonWidthButton{16, 20, 24, 24, 30};
inline constexpr std::array<double, 5> cursorHeight{14, 16, 18, 18, 18};
inline constexpr std::array<double, 5> dialHeightKnob{4, 5, 6, 6, 7};
inline constexpr std::array<double, 5> dialInsetKnob{2, 2.5, 3, 3, 3};
inline constexpr std::array<double, 5> disclosureFontSize{7.5, 8.5, 10, 11, 13};
inline constexpr std::array<double, 5> fieldsFontSizeSearchGlyph{11, 13, 13, 13, 13};
inline constexpr std::array<double, 5> fieldsInsetLeft{6, 6, 8, 8, 10};
inline constexpr std::array<double, 5> fieldsInsetRight{2, 2.5, 4, 6, 8};
inline constexpr std::array<double, 5> fieldsLeadingSearchGlyph{13, 15, 15, 15, 15};
inline constexpr std::array<double, 5> globalFontSize{10, 11, 13, 13, 13};
inline constexpr std::array<double, 5> globalHeight{16, 20, 24, 28, 36};
inline constexpr std::array<double, 5> globalRadius{4, 5, 6, 7, 9};
inline constexpr std::array<double, 5> menuFontSize{10, 11, 13, 13, 13};
inline constexpr std::array<double, 5> menuFontSizeSymbol{11, 11, 13, 13, 13};
inline constexpr std::array<double, 5> menuHeight{19, 22, 24, 24, 24};
inline constexpr std::array<double, 5> menuInsetBottomHeader{2, 3, 4, 4, 4};
inline constexpr std::array<double, 5> menuInsetLeftHeader{12, 16, 18, 18, 18};
inline constexpr std::array<double, 5> menuInsetSeparator{12, 16, 18, 18, 18};
inline constexpr std::array<double, 5> menuInsetTopHeader{3, 4, 5, 5, 5};
inline constexpr std::array<double, 5> menuWidthSymbol{6, 10, 12, 12, 12};
inline constexpr std::array<double, 5> popupFontSizeChevron{10, 11, 11, 13, 13};
inline constexpr std::array<double, 5> popupInsetLeft{7, 10, 12, 14, 18};
inline constexpr std::array<double, 5> radioButtonHeightDash{1.7, 2, 2, 2, 2};
inline constexpr std::array<double, 5> radioButtonSpacing{3, 3, 3, 5, 7};
inline constexpr std::array<double, 5> radioButtonWidth{12, 14, 16, 18, 18};
inline constexpr std::array<double, 5> radioButtonWidthDash{5.5, 6.5, 6.5, 8, 8};
inline constexpr std::array<double, 5> radioButtonWidthDot{4, 4.8, 4.8, 5, 5};
inline constexpr std::array<double, 5> segmentedControlHeightSeparator{10, 12, 14, 18, 20};
inline constexpr std::array<double, 5> segmentedControlMargins{6, 8, 10, 12, 14};
inline constexpr std::array<double, 5> sliderKnobHeight{12, 14, 16, 20, 20};
inline constexpr std::array<double, 5> sliderKnobHeightTicks{16, 18, 16, 20, 20};
inline constexpr std::array<double, 5> sliderKnobHeightTicksClicked{20, 23, 16, 20, 20};
inline constexpr std::array<double, 5> sliderKnobInset{2, 1, 0, -2, -2};
inline constexpr std::array<double, 5> sliderKnobWidth{16, 18, 20, 24, 24};
inline constexpr std::array<double, 5> sliderKnobWidthTicks{8, 10, 20, 24, 24};
inline constexpr std::array<double, 5> sliderKnobWidthTicksClicked{10, 13, 20, 24, 24};
inline constexpr std::array<double, 5> sliderTrackInsetHorizontal{1, 1, 1, 0, 0};
inline constexpr std::array<double, 5> sliderTrackInsetVertical{1, 1, 1, 0, 0};
inline constexpr std::array<double, 5> sliderTrackTickSpacing{2, 2, 2, 3, 3};
inline constexpr std::array<double, 5> stepperFontSize{8, 9, 12, 12, 12};
inline constexpr std::array<double, 5> stepperRadius{4, 5, 6, 7, 9};
inline constexpr std::array<double, 5> stepperWidth{13, 17, 20, 23, 30};
inline constexpr std::array<double, 5> stepperWidthSeparator{9, 11, 14, 15, 20};
inline constexpr std::array<double, 5> switchHeightTrack{16, 20, 24, 28, 36};
inline constexpr std::array<double, 5> switchInsetKnob{1.5, 2, 2, 2, 3};
inline constexpr std::array<double, 5> switchWidthKnob{21, 26, 32, 38, 47};
inline constexpr std::array<double, 5> switchWidthTrack{36, 44, 54, 64, 80};

// Type, in the system's font (Inter), at the weight and spacing that give the kit's
// type its widths and ink; from 20 px in its display cut (Inter Display), as Tokens.qml has it.
inline constexpr TextStyle bodyEmphasized{13, 600, 16, -0.15};
inline constexpr TextStyle bodyRegular{13, 400, 16, -0.15};
inline constexpr TextStyle calloutEmphasized{12, 600, 15, -0.15};
inline constexpr TextStyle calloutRegular{12, 400, 15, -0.15};
inline constexpr TextStyle caption1Emphasized{10, 500, 13, 0};
inline constexpr TextStyle caption1Regular{10, 400, 13, 0};
inline constexpr TextStyle caption2Emphasized{10, 600, 13, 0};
inline constexpr TextStyle caption2Regular{10, 500, 13, 0};
inline constexpr TextStyle controlLabel{13, 400, 16, -0.15};
inline constexpr TextStyle extraLargeTitle{48, 700, 56, -0.8};
inline constexpr TextStyle footnoteEmphasized{10, 600, 13, 0};
inline constexpr TextStyle footnoteRegular{10, 400, 13, 0};
inline constexpr TextStyle headlineEmphasized{13, 800, 16, -0.15};
inline constexpr TextStyle headlineRegular{13, 700, 16, -0.15};
inline constexpr TextStyle largeTitleEmphasized{26, 700, 32, -0.4};
inline constexpr TextStyle largeTitleRegular{26, 400, 32, -0.4};
inline constexpr TextStyle subheadlineEmphasized{11, 600, 14, -0.15};
inline constexpr TextStyle subheadlineRegular{11, 400, 14, -0.15};
inline constexpr TextStyle title1Emphasized{22, 600, 26, -0.3};
inline constexpr TextStyle title1Regular{22, 400, 26, -0.3};
inline constexpr TextStyle title2Emphasized{17, 700, 22, -0.4};
inline constexpr TextStyle title2Regular{17, 400, 22, -0.4};
inline constexpr TextStyle title3Emphasized{15, 600, 20, -0.3};
inline constexpr TextStyle title3Regular{15, 400, 20, -0.3};

// Shapes and the focus ring.
inline constexpr double windowRadius = 26;
inline constexpr double windowTitlebarRadius = 16;
inline constexpr double sheetRadius = 26;
inline constexpr double groupBoxRadius = 12;
inline constexpr double focusRingWidth = 3.5;
inline constexpr double focusRingOpacity = 0.251;
inline constexpr double focusRingInnerWidth = 1;
inline constexpr double focusRingInnerOpacity = 0.149;
inline constexpr double switchMarkMixedWidth = 10;
inline constexpr double switchMarkMixedHeight = 2.5;
inline constexpr double switchMarkOnWidth = 2;
inline constexpr double switchMarkOnHeight = 10;
inline constexpr double switchMarkOffSize = 6;
inline constexpr double switchMarkOffStroke = 1.5;

// Effects.
inline constexpr std::array<Shadow, 2> shadowsDarkPrimary{{{0, 36, 100, 0, 0xB2000000, false}, {0, 0, 1, 1, 0xFF000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsDarkQuaternary{{{0, 4, 20, 0, 0x73000000, false}, {0, 0, 1, 1, 0xFF000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsDarkSecondary{{{0, 8, 40, 0, 0xB2000000, false}, {0, 0, 1, 1, 0xFF000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsDarkTertiary{{{0, 36, 100, 0, 0x73000000, false}, {0, 0, 1, 1, 0xFF000000, false}}};
inline constexpr std::array<Shadow, 1> shadowsDarkWindowInnerShadow{{{0, 0, 1, 1, 0x33FFFFFF, true}}};
inline constexpr std::array<Shadow, 2> shadowsLightPrimary{{{0, 0, 3, 0, 0x8C000000, false}, {0, 36, 100, 0, 0x66000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsLightQuaternary{{{0, 0, 3, 0, 0x8C000000, false}, {0, 4, 20, 0, 0x40000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsLightSecondary{{{0, 0, 3, 0, 0x8C000000, false}, {0, 8, 40, 0, 0x40000000, false}}};
inline constexpr std::array<Shadow, 2> shadowsLightTertiary{{{0, 0, 3, 0, 0x8C000000, false}, {0, 36, 100, 0, 0x40000000, false}}};
inline constexpr std::array<Shadow, 1> shadowsLightWindowInnerShadow{{{0, 0, 3, 0, 0x1AFFFFFF, true}}};
inline constexpr std::array<Shadow, 2> windowShadow{{{0, 16, 48, 0, 0x59000000, false}, {0, 0, 0, 1, 0x3B000000, false}}};
inline constexpr std::array<Shadow, 3> switchKnobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
inline constexpr std::array<Shadow, 3> switchKnobGlassShadow{{{0, 0, 1, 0.25, 0x1AFFFFFF, true}, {-1.75, -1.75, 2, -1, 0xFFFFFFFF, true}, {1.75, 1.75, 1, -1, 0xFFFFFFFF, true}}};
inline constexpr double mediumBackgroundBlur = 30;
inline constexpr double liquidGlassDepthMediumAndLarge = 16;
inline constexpr double liquidGlassDepthRegular = 16;
inline constexpr double liquidGlassDispersion = 0;
inline constexpr double liquidGlassFrostLarge = 14;
inline constexpr double liquidGlassFrostMedium = 12;
inline constexpr double liquidGlassFrostRegular = 7;
inline constexpr double liquidGlassLightAngle = -45;
inline constexpr double liquidGlassOpacity = 60;
inline constexpr double liquidGlassRefraction = 100;
inline constexpr double liquidGlassSplayMediumAndLarge = 6;
inline constexpr double liquidGlassSplayRegular = 6;
inline constexpr double scrollEdgeEffectBlurRadius = 10;
inline constexpr double shadowBlurBG = 60;
inline constexpr double shadowBlurLayer = 30;

// Motion (WAVEOS_ADDITIONS).
inline constexpr int switchKnobDuration = 300;

// Control looks, by state.
inline constexpr std::array<ControlLook, 84> pushButtonLooks{{
    ControlLook{"borderless.off.clicked.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.off.clicked.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.off.disabled.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.off.disabled.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.off.idle.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.off.idle.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantSecondary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.clicked.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.clicked.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.disabled.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.disabled.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.idle.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderless.on.idle.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantSecondary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.clicked.active", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.disabled.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 0.5, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.disabled.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.idle.active", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.off.idle.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantSecondary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.disabled.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"borderlessBezel.on.idle.inactive", {{{Layer::Fill, 0}, {Layer::Fill, 0}}}, 0, 1, &labelsVibrantSecondary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsWhite, 0.5, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsWhite, 0.5, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"colored.on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.clicked.active", {{{Layer::Destructive, 0.25}, {Layer::Shade, 0.15}}}, 2, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.disabled.active", {{{Layer::Destructive, 0.25}, {Layer::Fill, 0}}}, 1, 0.5, &accentsRed, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &accentsRed, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.idle.active", {{{Layer::Destructive, 0.25}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.clicked.active", {{{Layer::Destructive, 0.25}, {Layer::Shade, 0.15}}}, 2, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.disabled.active", {{{Layer::Destructive, 0.25}, {Layer::Fill, 0}}}, 1, 0.5, &accentsRed, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &accentsRed, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.idle.active", {{{Layer::Destructive, 0.25}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"destructive.on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &accentsRed, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.clicked.active", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.disabled.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.idle.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.clicked.active", {{{Layer::Fill, 0.2}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.disabled.active", {{{Layer::Fill, 0.06}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.idle.active", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"neutral.on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsWhite, 0.5, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsWhite, 0.5, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsWhite, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"preferred.on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.clicked.active", {{{Layer::Accent, 0.1}, {Layer::Shade, 0.08}}}, 2, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.disabled.active", {{{Layer::Accent, 0.1}, {Layer::Fill, 0}}}, 1, 0.5, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.idle.active", {{{Layer::Accent, 0.1}, {Layer::Fill, 0}}}, 1, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.clicked.active", {{{Layer::Accent, 0.1}, {Layer::Shade, 0.08}}}, 2, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.disabled.active", {{{Layer::Accent, 0.1}, {Layer::Fill, 0}}}, 1, 0.5, &accentsBlue, 0.35, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.idle.active", {{{Layer::Accent, 0.1}, {Layer::Fill, 0}}}, 1, 1, &accentsBlue, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"secondary.on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
}};
inline constexpr std::array<ControlLook, 18> switchLooks{{
    ControlLook{"mixed.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, true, "mixed", &labelsWhite, 1},
    ControlLook{"mixed.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, true, "mixed", &switchMark, 1},
    ControlLook{"mixed.disabled.active", {{{Layer::Accent, 0.25}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, true, "mixed", &labelsWhite, 0.5},
    ControlLook{"mixed.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, true, "mixed", &switchMark, 0.5},
    ControlLook{"mixed.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, true, "mixed", &labelsWhite, 1},
    ControlLook{"mixed.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, true, "mixed", &switchMark, 1},
    ControlLook{"off.clicked.active", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, false, "off", &switchMark, 1},
    ControlLook{"off.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, false, "off", &switchMark, 1},
    ControlLook{"off.disabled.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, false, "off", &switchMark, 0.5},
    ControlLook{"off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, false, "off", &switchMark, 0.5},
    ControlLook{"off.idle.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, false, "off", &switchMark, 1},
    ControlLook{"off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, false, "off", &switchMark, 1},
    ControlLook{"on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, true, "on", &labelsWhite, 1},
    ControlLook{"on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0x00000000, true, 1, true, "on", &switchMark, 1},
    ControlLook{"on.disabled.active", {{{Layer::Accent, 0.25}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, true, "on", &labelsWhite, 0.5},
    ControlLook{"on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, nullptr, 0, "", nullptr, 0, 0xCCFFFFFF, true, 0.5, true, "on", &switchMark, 0.5},
    ControlLook{"on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, true, "on", &labelsWhite, 1},
    ControlLook{"on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, nullptr, 0, "", nullptr, 0, 0xFFFFFFFF, false, 1, true, "on", &switchMark, 1},
}};
inline constexpr std::array<ControlLook, 18> checkBoxLooks{{
    ControlLook{"mixed.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsVibrantPrimary, 1, "dash", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dash", &glyphsPrimaryDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dash", &glyphsNeutralDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.clicked.active", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.disabled.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.idle.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsVibrantPrimary, 1, "check", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "check", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "check", &glyphsPrimaryDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "check", &glyphsNeutralDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "check", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "check", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
}};
inline constexpr std::array<ControlLook, 18> radioButtonLooks{{
    ControlLook{"mixed.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsVibrantPrimary, 1, "dash", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dash", &glyphsPrimaryDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dash", &glyphsNeutralDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"mixed.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dash", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.clicked.active", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.clicked.inactive", {{{Layer::Fill, 0.15}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.disabled.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.idle.active", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"off.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "", nullptr, 0, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.clicked.active", {{{Layer::Accent, 1}, {Layer::Shade, 0.15}}}, 2, 1, &labelsVibrantPrimary, 1, "dot", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.clicked.inactive", {{{Layer::Fill, 0.13}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dot", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.disabled.active", {{{Layer::Accent, 0.5}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dot", &glyphsPrimaryDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.disabled.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 0.5, &labelsVibrantTertiary, 1, "dot", &glyphsNeutralDisabled, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.idle.active", {{{Layer::Accent, 1}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dot", &glyphsPrimaryIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
    ControlLook{"on.idle.inactive", {{{Layer::Fill, 0.05}, {Layer::Fill, 0}}}, 1, 1, &labelsVibrantPrimary, 1, "dot", &glyphsNeutralIdle, 1, 0x00000000, false, 0, false, "", nullptr, 0},
}};

// The second set of controls (pop-up and pull-down buttons, combo box, fields,
// steppers, segmented controls, sliders, progress, scroll bars, disclosure, help,
// colour well): measurements that do not change with size, then each one's table
// as Tokens.qml has it (see CppTables in build.py for how a value is written).
inline constexpr double colorWellRing = 3;
inline constexpr double colorWellSize = 28;
inline constexpr double colorWellSwatch = 18;
inline constexpr double colorWellSwatchInset = 5;
inline constexpr double dialKnobWidth = 2;
inline constexpr double disclosureChevronHeight = 16;
inline constexpr double disclosureChevronWidth = 8;
inline constexpr double disclosureFolderHeight = 24;
inline constexpr double disclosureFolderWidth = 16;
inline constexpr double disclosureHeaderHeight = 14;
inline constexpr double disclosureHeaderWidth = 24;
inline constexpr double helpButtonGlyphSize = 13;
inline constexpr double helpButtonSize = 24;
inline constexpr double popUpLabelSpacing = 8;
inline constexpr double popUpMenuSpacing = 6;
inline constexpr double progressBarHeightMedium = 10;
inline constexpr double progressBarHeightSmall = 6;
inline constexpr double progressBarSweep = 0.48;
inline constexpr double progressCircleLarge = 32;
inline constexpr double progressCircleLargeRingWidth = 5;
inline constexpr double progressCircleSmall = 16;
inline constexpr double progressCircleSmallRingWidth = 5;
inline constexpr double scrollBarInset = 3;
inline constexpr double scrollBarThumbMinimum = 8;
inline constexpr double scrollBarThumbWidth = 6;
inline constexpr double scrollBarWidth = 12;
inline constexpr double searchFieldRadius = 1000;
inline constexpr double searchGlyphWidth = 16;
inline constexpr double sliderTickCount = 11;
inline constexpr double sliderTickSize = 2;
inline constexpr double sliderTrackFrame = 6;
inline constexpr double sliderTrackOverhang = 3;
inline constexpr double stepperFieldSpacing = 4;
inline constexpr int progressSweepDuration = 1600;
inline constexpr int progressSpinDuration = 1000;
namespace popUpButtonLooks {
    namespace popUp_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &labelsPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_clicked
    namespace popUp_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * label = &labelsTertiary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsTertiary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_disabled
    namespace popUp_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &labelsPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_idle
    namespace pullDown_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &labelsPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_clicked
    namespace pullDown_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * label = &labelsTertiary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsTertiary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_disabled
    namespace pullDown_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &labelsPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_idle
} // namespace popUpButtonLooks
namespace popUpFormLooks {
    inline constexpr double discSize = 20;
    inline constexpr double discInset = 3.5;
    inline constexpr double labelSpacing = 13;
    inline constexpr Tint disc{&fillsOpaqueSecondary, 1};
    inline constexpr Tint discHeld{&fillsOpaquePrimary, 1};
    inline constexpr const ColorPair * label = &labelsPrimary;
    inline constexpr std::string_view indicator = "chevronUpDown";
    inline constexpr const ColorPair * indicatorColor = &labelsPrimary;
    inline constexpr double indicatorHeight = 10;
    inline constexpr double disabledOpacity = 0.35;
    inline constexpr double discDisabledOpacity = 0.5;
} // namespace popUpFormLooks
namespace toolbarButtonLooks {
    namespace popUp_clicked {
        inline constexpr const ColorPair * pressed = &fillsVibrantSecondary;
        inline constexpr double pressedOpacity = 1;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_clicked
    namespace popUp_disabled {
        inline constexpr std::string_view pressed = "";
        inline constexpr double pressedOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantTertiary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantTertiary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_disabled
    namespace popUp_idle {
        inline constexpr std::string_view pressed = "";
        inline constexpr double pressedOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronUpDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace popUp_idle
    namespace pullDown_clicked {
        inline constexpr const ColorPair * pressed = &fillsVibrantSecondary;
        inline constexpr double pressedOpacity = 1;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_clicked
    namespace pullDown_disabled {
        inline constexpr std::string_view pressed = "";
        inline constexpr double pressedOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantTertiary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantTertiary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_disabled
    namespace pullDown_idle {
        inline constexpr std::string_view pressed = "";
        inline constexpr double pressedOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
        inline constexpr std::string_view indicator = "chevronDown";
        inline constexpr const ColorPair * indicatorColor = &labelsVibrantPrimary;
        inline constexpr double indicatorOpacity = 1;
    } // namespace pullDown_idle
} // namespace toolbarButtonLooks
namespace fieldLooks {
    namespace disabled {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 0.5;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0392;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = false;
    } // namespace disabled
    namespace focused {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 1;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0784;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = true;
    } // namespace focused
    namespace idle {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 1;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0784;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = false;
    } // namespace idle
} // namespace fieldLooks
namespace searchFieldBezelLooks {
    namespace disabled {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 0.5;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0392;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = false;
    } // namespace disabled
    namespace focused {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 1;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0784;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = true;
    } // namespace focused
    namespace idle {
        inline constexpr const ColorPair * fill = &fieldFill;
        inline constexpr double fillOpacity = 1;
        inline constexpr const ColorPair * ring = &controlFill;
        inline constexpr double ringOpacity = 0.0784;
        inline constexpr double ringWidth = 1;
        inline constexpr bool focused = false;
    } // namespace idle
} // namespace searchFieldBezelLooks
namespace textFieldLooks {
    namespace disabled {
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace disabled
    namespace focused {
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * cursor = &accentsBlue;
        inline constexpr double cursorOpacity = 1;
        inline constexpr double cursorWidth = 2;
    } // namespace focused
    namespace idle {
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace idle
} // namespace textFieldLooks
namespace searchFieldLooks {
    namespace clear_clicked {
        inline constexpr std::string_view clear = "clear";
        inline constexpr const ColorPair * clearColor = &labelsVibrantPrimary;
        inline constexpr double clearOpacity = 1;
    } // namespace clear_clicked
    namespace clear_idle {
        inline constexpr std::string_view clear = "clear";
        inline constexpr const ColorPair * clearColor = &labelsVibrantSecondary;
        inline constexpr double clearOpacity = 1;
    } // namespace clear_idle
    namespace disabled {
        inline constexpr std::string_view magnifier = "magnifier";
        inline constexpr const ColorPair * magnifierColor = &glyphBlack;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr double textX = 26;
    } // namespace disabled
    namespace focused {
        inline constexpr std::string_view magnifier = "magnifier";
        inline constexpr const ColorPair * magnifierColor = &glyphBlack;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr double textX = 26;
    } // namespace focused
    namespace idle {
        inline constexpr std::string_view magnifier = "magnifier";
        inline constexpr const ColorPair * magnifierColor = &glyphBlack;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr double textX = 26;
    } // namespace idle
    namespace placeholder_disabled {
        inline constexpr const ColorPair * text = &labelsVibrantTertiary;
        inline constexpr double textOpacity = 1;
    } // namespace placeholder_disabled
    namespace placeholder_idle {
        inline constexpr const ColorPair * text = &labelsVibrantSecondary;
        inline constexpr double textOpacity = 1;
    } // namespace placeholder_idle
} // namespace searchFieldLooks
namespace toolbarSearchLooks {
    namespace focused {
        inline constexpr std::string_view text = "";
        inline constexpr double textOpacity = 0;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantSecondary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = true;
    } // namespace focused
    namespace placeholder {
        inline constexpr const ColorPair * text = &labelsVibrantSecondary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantSecondary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = false;
    } // namespace placeholder
    namespace placeholderDisabled {
        inline constexpr const ColorPair * text = &labelsVibrantTertiary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantTertiary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = false;
    } // namespace placeholderDisabled
    namespace typing {
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantSecondary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = true;
    } // namespace typing
    namespace value {
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantSecondary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = false;
    } // namespace value
    namespace valueDisabled {
        inline constexpr const ColorPair * text = &labelsVibrantTertiary;
        inline constexpr double textOpacity = 1;
        inline constexpr const ColorPair * magnifierColor = &labelsVibrantTertiary;
        inline constexpr double magnifierOpacity = 1;
        inline constexpr bool focused = false;
    } // namespace valueDisabled
} // namespace toolbarSearchLooks
namespace comboBoxLooks {
    namespace buttonClicked {
        inline constexpr std::string_view field = "idle";
        inline constexpr std::array<Tint, 1> button{{{&controlFill, 0.15}}};
        inline constexpr double buttonOpacity = 1;
        inline constexpr std::string_view chevron = "chevronDown";
        inline constexpr const ColorPair * chevronColor = &labelsVibrantPrimary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace buttonClicked
    namespace disabled {
        inline constexpr std::string_view field = "disabled";
        inline constexpr std::array<Tint, 1> button{{{&controlFill, 0.05}}};
        inline constexpr double buttonOpacity = 0.5;
        inline constexpr std::string_view chevron = "chevronDown";
        inline constexpr const ColorPair * chevronColor = &labelsVibrantTertiary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace disabled
    namespace fieldClicked {
        inline constexpr std::string_view field = "focused";
        inline constexpr std::array<Tint, 1> button{{{&controlFill, 0.05}}};
        inline constexpr double buttonOpacity = 1;
        inline constexpr std::string_view chevron = "chevronDown";
        inline constexpr const ColorPair * chevronColor = &labelsVibrantPrimary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace fieldClicked
    namespace idle {
        inline constexpr std::string_view field = "idle";
        inline constexpr std::array<Tint, 1> button{{{&controlFill, 0.05}}};
        inline constexpr double buttonOpacity = 1;
        inline constexpr std::string_view chevron = "chevronDown";
        inline constexpr const ColorPair * chevronColor = &labelsVibrantPrimary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace idle
} // namespace comboBoxLooks
namespace stepperLooks {
    namespace form_disabled_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantTertiary;
        inline constexpr double textOpacity = 1;
    } // namespace form_disabled_active
    namespace form_downClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace form_downClicked_active
    namespace form_focused_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace form_focused_active
    namespace form_idle_active {
        inline constexpr double upOpacity = 1;
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
        inline constexpr const ColorPair * text = &labelsVibrantPrimary;
        inline constexpr double textOpacity = 1;
    } // namespace form_idle_active
    namespace form_upClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 0;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace form_upClicked_active
    namespace insideField_disabled_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_disabled_active
    namespace insideField_disabled_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_disabled_inactive
    namespace insideField_downClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_downClicked_active
    namespace insideField_downClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_downClicked_inactive
    namespace insideField_idle_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_idle_active
    namespace insideField_idle_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_idle_inactive
    namespace insideField_upClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_upClicked_active
    namespace insideField_upClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace insideField_upClicked_inactive
    namespace noField_disabled_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_disabled_active
    namespace noField_disabled_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_disabled_inactive
    namespace noField_downClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_downClicked_active
    namespace noField_downClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_downClicked_inactive
    namespace noField_idle_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_idle_active
    namespace noField_idle_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_idle_inactive
    namespace noField_upClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_upClicked_active
    namespace noField_upClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace noField_upClicked_inactive
    namespace outsideField_disabled_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_disabled_active
    namespace outsideField_disabled_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 0.5;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 0.5;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.0588;
        inline constexpr const ColorPair * chevronColor = &labelsTertiary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_disabled_inactive
    namespace outsideField_downClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_downClicked_active
    namespace outsideField_downClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.15}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_downClicked_inactive
    namespace outsideField_idle_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_idle_active
    namespace outsideField_idle_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.05}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_idle_inactive
    namespace outsideField_upClicked_active {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_upClicked_active
    namespace outsideField_upClicked_inactive {
        inline constexpr std::array<Tint, 1> up{{{&controlFill, 0.15}}};
        inline constexpr double upOpacity = 1;
        inline constexpr std::array<Tint, 1> down{{{&controlFill, 0.05}}};
        inline constexpr double downOpacity = 1;
        inline constexpr const ColorPair * separator = &controlFill;
        inline constexpr double separatorOpacity = 0.1216;
        inline constexpr const ColorPair * chevronColor = &labelsPrimary;
        inline constexpr double chevronOpacity = 1;
    } // namespace outsideField_upClicked_inactive
} // namespace stepperLooks
namespace segmentLooks {
    namespace off_clicked_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace off_clicked_active
    namespace off_clicked_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace off_clicked_inactive
    namespace off_disabled_active {
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralDisabled;
        inline constexpr double labelOpacity = 1;
    } // namespace off_disabled_active
    namespace off_disabled_inactive {
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralDisabled;
        inline constexpr double labelOpacity = 1;
    } // namespace off_disabled_inactive
    namespace off_idle_active {
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace off_idle_active
    namespace off_idle_inactive {
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace off_idle_inactive
    namespace on_clicked_active {
        inline constexpr std::array<Tint, 2> bezel{{{&controlsTint, 1}, {&controlShade, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsPrimaryIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace on_clicked_active
    namespace on_clicked_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.13}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace on_clicked_inactive
    namespace on_disabled_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 0.5}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * label = &glyphsPrimaryDisabled;
        inline constexpr double labelOpacity = 1;
    } // namespace on_disabled_active
    namespace on_disabled_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * label = &glyphsNeutralDisabled;
        inline constexpr double labelOpacity = 1;
    } // namespace on_disabled_inactive
    namespace on_idle_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 1}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsPrimaryIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace on_idle_active
    namespace on_idle_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * label = &glyphsNeutralIdle;
        inline constexpr double labelOpacity = 1;
    } // namespace on_idle_inactive
} // namespace segmentLooks
namespace toolbarSegmentLooks {
    namespace disabled {
        inline constexpr std::string_view fill = "";
        inline constexpr double fillOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantTertiary;
        inline constexpr double labelOpacity = 1;
    } // namespace disabled
    namespace idle {
        inline constexpr std::string_view fill = "";
        inline constexpr double fillOpacity = 0;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
    } // namespace idle
    namespace selected {
        inline constexpr const ColorPair * fill = &fillsVibrantSecondaryAlpha;
        inline constexpr double fillOpacity = 1;
        inline constexpr const ColorPair * label = &labelsVibrantPrimary;
        inline constexpr double labelOpacity = 1;
    } // namespace selected
} // namespace toolbarSegmentLooks
namespace sliderLooks {
    namespace centredFilled_clicked_active {
        inline constexpr std::array<Tint, 2> bezel{{{&controlsTint, 1}, {&controlShade, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_clicked_active
    namespace centredFilled_clicked_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.13}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_clicked_inactive
    namespace centredFilled_disabled_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 0.25}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_disabled_active
    namespace centredFilled_disabled_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_disabled_inactive
    namespace centredFilled_idle_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 1}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_idle_active
    namespace centredFilled_idle_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * midline = &labelsVibrantTertiary;
        inline constexpr double midlineOpacity = 1;
        inline constexpr double midlineWidth = 2;
    } // namespace centredFilled_idle_inactive
    namespace centredUnfilled_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &labelsTertiary;
        inline constexpr double tickOpacity = 1;
    } // namespace centredUnfilled_clicked
    namespace centredUnfilled_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &glyphBlack;
        inline constexpr double tickOpacity = 0.1;
    } // namespace centredUnfilled_disabled
    namespace centredUnfilled_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &labelsTertiary;
        inline constexpr double tickOpacity = 1;
    } // namespace centredUnfilled_idle
    namespace filled_clicked_active {
        inline constexpr std::array<Tint, 2> bezel{{{&controlsTint, 1}, {&controlShade, 0.15}}};
        inline constexpr double bezelOpacity = 1;
    } // namespace filled_clicked_active
    namespace filled_clicked_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.13}}};
        inline constexpr double bezelOpacity = 1;
    } // namespace filled_clicked_inactive
    namespace filled_disabled_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 0.25}}};
        inline constexpr double bezelOpacity = 0.5;
    } // namespace filled_disabled_active
    namespace filled_disabled_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
    } // namespace filled_disabled_inactive
    namespace filled_idle_active {
        inline constexpr std::array<Tint, 1> bezel{{{&controlsTint, 1}}};
        inline constexpr double bezelOpacity = 1;
    } // namespace filled_idle_active
    namespace filled_idle_inactive {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
    } // namespace filled_idle_inactive
    namespace knob_default_clicked {
        inline constexpr std::uint32_t knobFill = 0x00FFFFFF;
        inline constexpr bool knobGlass = true;
        inline constexpr double knobOpacity = 1;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_default_clicked
    namespace knob_default_disabled {
        inline constexpr std::uint32_t knobFill = 0xDFFFFFFF;
        inline constexpr bool knobGlass = false;
        inline constexpr double knobOpacity = 0.5;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_default_disabled
    namespace knob_default_idle {
        inline constexpr std::uint32_t knobFill = 0xDFFFFFFF;
        inline constexpr bool knobGlass = false;
        inline constexpr double knobOpacity = 1;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_default_idle
    namespace knob_ticked_clicked {
        inline constexpr std::uint32_t knobFill = 0x00FFFFFF;
        inline constexpr bool knobGlass = true;
        inline constexpr double knobOpacity = 1;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_ticked_clicked
    namespace knob_ticked_disabled {
        inline constexpr std::uint32_t knobFill = 0xDFFFFFFF;
        inline constexpr bool knobGlass = false;
        inline constexpr double knobOpacity = 0.5;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_ticked_disabled
    namespace knob_ticked_idle {
        inline constexpr std::uint32_t knobFill = 0xDFFFFFFF;
        inline constexpr bool knobGlass = false;
        inline constexpr double knobOpacity = 1;
        inline constexpr std::array<Shadow, 3> knobShadow{{{0, 0, 44, 0, 0x1A000000, false}, {0, 0, 4, 0, 0x0D000000, false}, {0, 0, 1, 0, 0x0D000000, false}}};
    } // namespace knob_ticked_idle
    namespace unfilled_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &glyphBlack;
        inline constexpr double tickOpacity = 0.25;
    } // namespace unfilled_clicked
    namespace unfilled_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &glyphBlack;
        inline constexpr double tickOpacity = 0.1;
    } // namespace unfilled_disabled
    namespace unfilled_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * tick = &glyphBlack;
        inline constexpr double tickOpacity = 0.25;
    } // namespace unfilled_idle
} // namespace sliderLooks
namespace dialLooks {
    namespace clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * knob = &glyphsNeutralIdle;
        inline constexpr double knobOpacity = 1;
    } // namespace clicked
    namespace disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr const ColorPair * knob = &glyphsNeutralDisabled;
        inline constexpr double knobOpacity = 1;
    } // namespace disabled
    namespace idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr const ColorPair * knob = &glyphsNeutralIdle;
        inline constexpr double knobOpacity = 1;
    } // namespace idle
} // namespace dialLooks
namespace disclosureLooks {
    namespace button_closed_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_closed_clicked
    namespace button_closed_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_closed_disabled
    namespace button_closed_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_closed_idle
    namespace button_open_clicked {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.15}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr std::string_view glyph = "chevronUp";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_open_clicked
    namespace button_open_disabled {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 0.5;
        inline constexpr std::string_view glyph = "chevronUp";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_open_disabled
    namespace button_open_idle {
        inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
        inline constexpr double bezelOpacity = 1;
        inline constexpr std::string_view glyph = "chevronUp";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
    } // namespace button_open_idle
    namespace chevron_closed {
        inline constexpr std::string_view glyph = "chevronRight";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 10;
        inline constexpr double glyphWeight = 600;
    } // namespace chevron_closed
    namespace chevron_open {
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 10;
        inline constexpr double glyphWeight = 600;
    } // namespace chevron_open
    namespace folder_closed {
        inline constexpr std::string_view glyph = "chevronRight";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 11;
        inline constexpr double glyphWeight = 700;
    } // namespace folder_closed
    namespace folder_open {
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 11;
        inline constexpr double glyphWeight = 700;
    } // namespace folder_open
    namespace header_closed {
        inline constexpr std::string_view glyph = "chevronRight";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 11;
        inline constexpr double glyphWeight = 700;
    } // namespace header_closed
    namespace header_open {
        inline constexpr std::string_view glyph = "chevronDown";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
        inline constexpr double glyphSize = 11;
        inline constexpr double glyphWeight = 700;
    } // namespace header_open
} // namespace disclosureLooks
namespace helpButtonLooks {
    namespace disabled {
        inline constexpr const ColorPair * fill = &helpButtonFill;
        inline constexpr double fillOpacity = 0.5;
        inline constexpr std::string_view glyph = "help";
        inline constexpr const ColorPair * glyphColor = &labelsTertiary;
        inline constexpr double glyphOpacity = 1;
    } // namespace disabled
    namespace idle {
        inline constexpr const ColorPair * fill = &helpButtonFill;
        inline constexpr double fillOpacity = 1;
        inline constexpr std::string_view glyph = "help";
        inline constexpr const ColorPair * glyphColor = &labelsPrimary;
        inline constexpr double glyphOpacity = 1;
    } // namespace idle
} // namespace helpButtonLooks
namespace colorWellGradients {
    inline constexpr std::array<GradientStop, 6> spectrum{{{0, 0xFFFF0000}, {0.2, 0xFFFB00FF}, {0.4, 0xFF00A1FF}, {0.6, 0xFF44FF00}, {0.8, 0xFFFFF700}, {1, 0xFFFF0000}}};
    inline constexpr std::array<GradientStop, 4> highlight{{{0.04, 0xFFFFFFFF}, {0.4135, 0xA8FFFFFF}, {0.7356, 0x54FFFFFF}, {0.96, 0x00FFFFFF}}};
} // namespace colorWellGradients
namespace progressLooks {
    namespace bar {
        inline constexpr std::array<Tint, 1> track{{{&controlFill, 0.05}}};
        inline constexpr double trackOpacity = 1;
        inline constexpr std::array<Tint, 1> fill{{{&controlsTint, 1}}};
        inline constexpr double fillOpacity = 1;
    } // namespace bar
    namespace circle {
        inline constexpr const ColorPair * track = &labelsQuinary;
        inline constexpr double trackOpacity = 1;
        inline constexpr const ColorPair * arc = &controlsTint;
        inline constexpr double arcOpacity = 1;
    } // namespace circle
} // namespace progressLooks
namespace scrollBarLook {
    inline constexpr const ColorPair * thumb = &controlFill;
    inline constexpr double thumbOpacity = 0.149;
} // namespace scrollBarLook
namespace segmentedControl {
    inline constexpr std::array<Tint, 1> bezel{{{&controlFill, 0.05}}};
    inline constexpr double bezelOpacity = 1;
    inline constexpr const ColorPair * separator = &labelsVibrantQuaternary;
    inline constexpr double separatorOpacity = 1;
    inline constexpr double separatorWidth = 1;
    inline constexpr double overlap = 1;
} // namespace segmentedControl
namespace toolbarButtonSizes {
    namespace popUp_medium {
        inline constexpr double height = 24;
        inline constexpr double paddingLeft = 6;
        inline constexpr double paddingRight = 6;
        inline constexpr double spacing = 2;
        inline constexpr double labelSize = 13;
        inline constexpr double labelWeight = 500;
        inline constexpr double lineHeight = 22;
        inline constexpr double indicatorSize = 10;
        inline constexpr double indicatorWeight = 600;
        inline constexpr double indicatorWidth = 8;
    } // namespace popUp_medium
    namespace popUp_xl {
        inline constexpr double height = 36;
        inline constexpr double paddingLeft = 8;
        inline constexpr double paddingRight = 8;
        inline constexpr double spacing = 2;
        inline constexpr double labelSize = 13;
        inline constexpr double labelWeight = 500;
        inline constexpr double lineHeight = 22;
        inline constexpr double indicatorSize = 13;
        inline constexpr double indicatorWeight = 600;
        inline constexpr double indicatorWidth = 10;
    } // namespace popUp_xl
    namespace pullDown_medium {
        inline constexpr double height = 24;
        inline constexpr double paddingLeft = 6;
        inline constexpr double paddingRight = 6;
        inline constexpr double spacing = 2;
        inline constexpr double labelSize = 10;
        inline constexpr double labelWeight = 600;
        inline constexpr double lineHeight = 22;
        inline constexpr double indicatorSize = 10;
        inline constexpr double indicatorWeight = 700;
        inline constexpr double indicatorWidth = 10;
    } // namespace pullDown_medium
    namespace pullDown_xl {
        inline constexpr double height = 36;
        inline constexpr double paddingLeft = 8;
        inline constexpr double paddingRight = 8;
        inline constexpr double spacing = 2;
        inline constexpr double labelSize = 13;
        inline constexpr double labelWeight = 500;
        inline constexpr double lineHeight = 22;
        inline constexpr double indicatorSize = 13;
        inline constexpr double indicatorWeight = 600;
        inline constexpr double indicatorWidth = 12;
    } // namespace pullDown_xl
} // namespace toolbarButtonSizes
namespace toolbarSearchSizes {
    namespace medium {
        inline constexpr double height = 24;
        inline constexpr double padding = 6;
        inline constexpr double spacing = 4;
        inline constexpr double glyphSize = 16;
        inline constexpr double width = 130;
    } // namespace medium
    namespace xl {
        inline constexpr double height = 36;
        inline constexpr double padding = 10;
        inline constexpr double spacing = 6;
        inline constexpr double glyphSize = 16;
        inline constexpr double width = 130;
    } // namespace xl
} // namespace toolbarSearchSizes
namespace toolbarSegmentSizes {
    namespace medium {
        inline constexpr double buttonWidth = 36;
        inline constexpr double buttonHeight = 20;
        inline constexpr double labelSize = 10;
        inline constexpr double labelWeight = 600;
        inline constexpr double height = 24;
        inline constexpr double padding = 2;
        inline constexpr double spacer = 3;
    } // namespace medium
    namespace xl {
        inline constexpr double buttonWidth = 32;
        inline constexpr double buttonHeight = 28;
        inline constexpr double labelSize = 13;
        inline constexpr double labelWeight = 500;
        inline constexpr double height = 36;
        inline constexpr double padding = 4;
        inline constexpr double spacer = 4;
    } // namespace xl
} // namespace toolbarSegmentSizes

// How the kit's symbols are drawn without their font (Glyph.qml draws the same).
namespace glyphGeometry {
    inline constexpr std::array<std::array<double, 2>, 6> stroke{{{800, 0.19}, {700, 0.17}, {600, 0.15}, {500, 0.13}, {400, 0.11}, {0, 0.09}}};
    namespace box {
        inline constexpr std::array<double, 2> chevronDown{0.73, 0.38};
        inline constexpr std::array<double, 2> chevronUp{0.73, 0.38};
        inline constexpr std::array<double, 2> chevronLeft{0.38, 0.73};
        inline constexpr std::array<double, 2> chevronRight{0.38, 0.73};
        inline constexpr std::array<double, 2> chevronUpDown{0.65, 0.92};
        inline constexpr std::array<double, 2> magnifier{0.94, 0.94};
        inline constexpr std::array<double, 2> clear{0.94, 0.94};
        inline constexpr std::array<double, 2> help{0.6, 1};
    } // namespace box
    inline constexpr double upDownArm = 0.36;
    inline constexpr double magnifierRadius = 0.36;
    inline constexpr double clearCross = 0.34;
    inline constexpr double clearStroke = 0.11;
    inline constexpr double markStroke = 0.7;
    namespace markLines {
        inline constexpr std::array<std::array<std::array<double, 2>, 3>, 1> check{{{{{0.16, 0.55}, {0.4, 0.82}, {0.84, 0.18}}}}};
        inline constexpr std::array<std::array<std::array<double, 2>, 2>, 1> dash{{{{{0.22, 0.5}, {0.78, 0.5}}}}};
        inline constexpr std::array<std::array<std::array<double, 2>, 2>, 2> close{{{{{0.25, 0.25}, {0.75, 0.75}}}, {{{0.75, 0.25}, {0.25, 0.75}}}}};
        inline constexpr std::array<std::array<std::array<double, 2>, 2>, 1> minimize{{{{{0.2, 0.5}, {0.8, 0.5}}}}};
        inline constexpr std::array<std::array<std::array<double, 2>, 2>, 1> info{{{{{0.5, 0.46}, {0.5, 0.74}}}}};
    } // namespace markLines
    namespace markShapes {
        inline constexpr std::array<std::array<std::array<double, 2>, 3>, 2> zoom{{{{{0.22, 0.22}, {0.66, 0.22}, {0.22, 0.66}}}, {{{0.78, 0.78}, {0.34, 0.78}, {0.78, 0.34}}}}};
    } // namespace markShapes
    namespace markDots {
        inline constexpr std::array<std::array<double, 3>, 1> info{{{0.5, 0.31, 0.06}}};
        inline constexpr std::array<std::array<double, 3>, 3> more{{{0.2, 0.5, 0.075}, {0.5, 0.5, 0.075}, {0.8, 0.5, 0.075}}};
    } // namespace markDots
    inline constexpr double infoRing = 0.86;
    inline constexpr double infoRingStroke = 0.8;
} // namespace glyphGeometry

// The containers: menus, popovers, tool tips, alerts, sheets, notifications, window
// chrome and toolbars, sidebars, lists, forms and the Liquid Wave they are made of.
namespace liquidGlassLooks {
    namespace large {
        inline constexpr double radius = 34;
        inline constexpr Tint fill{&glassLarge, 1};
        inline constexpr std::array<Shadow, 1> shadow{{{0, 8, 40, 0, 0x1F000000, false}}};
        inline constexpr double frost = 14;
        inline constexpr double specular = 0.67;
        inline constexpr double lightAngle = -45;
        inline constexpr double bevel = 1;
    } // namespace large
    namespace medium {
        inline constexpr double radius = 34;
        inline constexpr Tint fill{&glassMedium, 1};
        inline constexpr std::array<Shadow, 1> shadow{{{0, 8, 40, 0, 0x1F000000, false}}};
        inline constexpr double frost = 12;
        inline constexpr double specular = 0.67;
        inline constexpr double lightAngle = -45;
        inline constexpr double bevel = 1;
    } // namespace medium
    namespace small {
        inline constexpr double radius = 296;
        inline constexpr Tint fill{&toolbarGlass, 1};
        inline constexpr std::array<Shadow, 1> shadow{{{0, 8, 40, 0, 0x1F000000, false}}};
        inline constexpr double frost = 7;
        inline constexpr double specular = 0.67;
        inline constexpr double lightAngle = -45;
        inline constexpr double bevel = 1;
    } // namespace small
    namespace smallPrimary {
        inline constexpr double radius = 1000;
        inline constexpr Tint fill{&accentsBlue, 1};
        inline constexpr std::array<Shadow, 1> shadow{{{0, 8, 40, 0, 0x1F000000, false}}};
        inline constexpr double frost = 7;
        inline constexpr double specular = 0.67;
        inline constexpr double lightAngle = -45;
        inline constexpr double bevel = 1;
    } // namespace smallPrimary
} // namespace liquidGlassLooks
namespace menuLooks {
    inline constexpr double radius = 13;
    inline constexpr std::array<double, 4> padding{5, 12, 5, 12};
    inline constexpr std::array<Shadow, 2> shadow{{{0, 0, 25, 0, 0x29000000, false}, {0, 0, 2, 0, 0x1A000000, false}}};
    inline constexpr std::string_view glass = "medium";
    namespace idle {
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint checkmark{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint chevron{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint shortcut{&labelsVibrantTertiaryAlpha, 1};
    } // namespace idle
    namespace highlighted {
        inline constexpr Tint label{&labelsWhite, 1};
        inline constexpr Tint symbol{&graysWhite, 1};
        inline constexpr Tint checkmark{&labelsWhite, 1};
        inline constexpr Tint chevron{&labelsWhite, 1};
        inline constexpr Tint shortcut{&labelsWhite, 1};
        inline constexpr Tint highlight{&accentsBlue, 1};
    } // namespace highlighted
    namespace disabled {
        inline constexpr Tint label{&labelsVibrantTertiaryAlpha, 1};
        inline constexpr Tint symbol{&labelsVibrantTertiaryAlpha, 1};
        inline constexpr Tint checkmark{&labelsVibrantTertiaryAlpha, 1};
        inline constexpr Tint chevron{&labelsVibrantTertiaryAlpha, 1};
        inline constexpr Tint shortcut{&labelsVibrantTertiaryAlpha, 1};
    } // namespace disabled
    namespace open {
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint checkmark{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint chevron{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr Tint shortcut{&labelsVibrantTertiaryAlpha, 1};
        inline constexpr Tint highlight{&fillsVibrantSecondaryAlpha, 1};
    } // namespace open
    inline constexpr double highlightOutset = 7;
    inline constexpr double highlightRadius = 8;
    inline constexpr double spacing = 8;
    inline constexpr double checkColumn = 24;
    inline constexpr double checkmarkX = 6;
    inline constexpr double checkmarkWidth = 12;
    inline constexpr TextStyle checkmarkFont{10, 700, 16, 0};
    inline constexpr double labelWeight = 500;
    inline constexpr double chevronWeight = 700;
    inline constexpr double chevronWidth = 12;
    inline constexpr double shortcutKeyWidth = 12;
    inline constexpr double shortcutSpacing = 1;
    inline constexpr double separatorHeight = 11;
    inline constexpr double separatorThickness = 1;
    inline constexpr Tint separator{&fillsVibrantSecondaryAlpha, 1};
    inline constexpr Tint header{&labelsVibrantSecondaryAlpha, 1};
    inline constexpr TextStyle headerFont{10, 700, 10, 0};
    inline constexpr double headerSpacing = 10;
} // namespace menuLooks
namespace popoverLooks {
    inline constexpr double radius = 20;
    inline constexpr double arrowDepth = 10.5;
    inline constexpr double arrowWidth = 35.44;
    inline constexpr double arrowInset = 27.02;
    inline constexpr Tint fill{&popoverFill, 1};
    inline constexpr std::array<Shadow, 2> shadow{{{0, 4, 20, 0, 0x26000000, false}, {0, 0, 2.5, 0, 0x80000000, false}}};
} // namespace popoverLooks
namespace toolTipLooks {
    inline constexpr double radius = 1;
    inline constexpr std::array<double, 4> padding{3, 6, 2, 6};
    inline constexpr Tint fill{&materialThick, 1};
    inline constexpr double blur = 20;
    inline constexpr std::array<Shadow, 1> shadow{{{0, 1, 3, 0, 0x33000000, false}}};
    inline constexpr Tint label{&textVibrantPrimary, 1};
    inline constexpr TextStyle font{11, 500, 13, 0};
} // namespace toolTipLooks
namespace alertLooks {
    inline constexpr double width = 260;
    inline constexpr double radius = 26;
    inline constexpr std::string_view glass = "medium";
    inline constexpr std::array<double, 4> padding{20, 16, 16, 16};
    inline constexpr double spacing = 16;
    inline constexpr std::array<Shadow, 2> shadow{{{0, 17, 45, 0, 0x80000000, false}, {0, 0, 1, 0, 0x33000000, false}}};
    inline constexpr std::array<double, 4> textPadding{0, 6, 2, 6};
    inline constexpr double textSpacing = 10;
    inline constexpr Tint title{&labelsPrimary, 1};
    inline constexpr TextStyle titleFont{13, 700, 16, 0};
    inline constexpr Tint message{&labelsPrimary, 1};
    inline constexpr TextStyle messageFont{11, 400, 14, 0};
    inline constexpr double iconSize = 64;
    inline constexpr std::array<double, 4> iconPadding{0, 6, 0, 6};
    inline constexpr std::array<Shadow, 1> iconShadow{{{0, 1, 2, 0, 0x40000000, false}}};
    inline constexpr double stackedButtonHeight = 28;
    inline constexpr double stackedSpacing = 6;
    inline constexpr double sideButtonHeight = 32;
    inline constexpr double sideSpacing = 8;
    inline constexpr double buttonPadding = 8;
    inline constexpr TextStyle buttonFont{13, 500, 16, 0};
    namespace buttons {
        namespace destructive {
            inline constexpr Tint fill{&accentsRed, 0.2314};
            inline constexpr Tint label{&accentsRed, 1};
        } // namespace destructive
        namespace primary {
            inline constexpr Tint fill{&accentsBlue, 1};
            inline constexpr Tint label{&labelsWhite, 1};
        } // namespace primary
        namespace secondary {
            inline constexpr Tint fill{&fillsVibrantSecondaryAlpha, 1};
            inline constexpr Tint label{&labelsPrimary, 1};
        } // namespace secondary
    } // namespace buttons
} // namespace alertLooks
namespace sheetLooks {
    inline constexpr double radius = 26;
    inline constexpr std::array<double, 4> padding{20, 20, 20, 20};
    inline constexpr double spacing = 20;
    inline constexpr std::array<Shadow, 2> shadow{{{0, 16, 48, 0, 0x59000000, false}, {0, 0, 0, 1, 0x3B000000, false}}};
    inline constexpr Tint dim{&controlShade, 0.2};
} // namespace sheetLooks
namespace notificationLooks {
    inline constexpr double width = 344;
    inline constexpr double radius = 16;
    inline constexpr std::string_view glass = "medium";
    inline constexpr std::array<double, 4> padding{12, 9, 12, 13};
    inline constexpr double spacing = 13;
    inline constexpr double iconSize = 32;
    inline constexpr Tint title{&labelsPrimary, 1};
    inline constexpr TextStyle titleFont{13, 700, 16, -0.26};
    inline constexpr Tint body{&labelsPrimary, 1};
    inline constexpr TextStyle bodyFont{13, 400, 16, -0.104};
    inline constexpr Tint time{&labelsVibrantTertiaryAlpha, 1};
    inline constexpr TextStyle timeFont{11, 400, 14, 0};
    inline constexpr double imageRadius = 6;
    inline constexpr double endSpacing = 7;
} // namespace notificationLooks
namespace windowLooks {
    namespace standard {
        inline constexpr double size = 14;
        inline constexpr double spacing = 9;
        inline constexpr double padding = 1;
        inline constexpr Tint close{&windowControlClose, 1};
        inline constexpr Tint minimize{&windowControlMinimize, 1};
        inline constexpr Tint zoom{&windowControlZoom, 1};
        inline constexpr Tint closeRim{&windowControlCloseRim, 1};
        inline constexpr Tint minimizeRim{&windowControlMinimizeRim, 1};
        inline constexpr Tint zoomRim{&windowControlZoomRim, 1};
        inline constexpr Tint inactive{&windowControlInactive, 1};
        inline constexpr Tint inactiveRim{&windowControlInactiveRim, 1};
        inline constexpr double rimWidth = 0.5;
    } // namespace standard
    namespace utility {
        inline constexpr double size = 10;
        inline constexpr double spacing = 7;
        inline constexpr double padding = 3;
        inline constexpr Tint close{&windowControlClose, 1};
        inline constexpr Tint minimize{&windowControlMinimize, 1};
        inline constexpr Tint zoom{&windowControlZoom, 1};
        inline constexpr Tint closeRim{&windowControlCloseRim, 1};
        inline constexpr Tint minimizeRim{&windowControlMinimizeRim, 1};
        inline constexpr Tint zoomRim{&windowControlZoomRim, 1};
        inline constexpr Tint inactive{&windowControlInactive, 1};
        inline constexpr Tint inactiveRim{&windowControlInactiveRim, 1};
        inline constexpr double rimWidth = 0.5;
    } // namespace utility
    namespace mark {
        inline constexpr const ColorPair * color = &graysBlack;
        inline constexpr double opacity = 0.5;
        inline constexpr double span = 0.5;
    } // namespace mark
    namespace titleBar {
        inline constexpr std::array<double, 4> padding{8, 8, 8, 8};
        inline constexpr double spacing = 16;
        inline constexpr Tint title{&windowTitle, 1};
        inline constexpr TextStyle titleFont{15, 700, 16, 0};
        inline constexpr Tint subtitle{&labelsSecondary, 1};
        inline constexpr TextStyle subtitleFont{11, 500, 11, 0};
        inline constexpr double titleSpacing = 0;
        inline constexpr Tint symbol{&labelsSecondary, 1};
        inline constexpr double symbolSpacing = 3;
        inline constexpr TextStyle titleFontOverSubtitle{13, 700, 16, 0};
    } // namespace titleBar
    namespace utilityPanel {
        inline constexpr double radius = 15;
        inline constexpr const ColorPair * fill = &windowBackground;
        inline constexpr std::array<Shadow, 1> shadow{{{0, 5, 20, 0, 0x4D000000, false}}};
        inline constexpr double titleBarHeight = 24;
        inline constexpr double controlsInset = 5;
        inline constexpr Tint title{&labelsPrimary, 1};
        inline constexpr TextStyle titleFont{13, 700, 13, 0};
        inline constexpr Tint divider{&labelsQuaternary, 1};
    } // namespace utilityPanel
    namespace toolbar {
        inline constexpr std::array<double, 4> padding{8, 8, 8, 8};
        inline constexpr double spacing = 8;
        inline constexpr double height = 52;
        inline constexpr Tint title{&windowTitle, 1};
        inline constexpr TextStyle titleFont{15, 700, 16, 0};
    } // namespace toolbar
    namespace toolbarButtons {
        namespace medium_clicked {
            inline constexpr double height = 24;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{2, 2, 2, 2};
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{10, 600, 22, 0};
            inline constexpr Tint fill{&fillsVibrantSecondaryAlpha, 1};
        } // namespace medium_clicked
        namespace medium_disabled {
            inline constexpr double height = 24;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{2, 2, 2, 2};
            inline constexpr Tint symbol{&labelsVibrantTertiaryAlpha, 1};
            inline constexpr TextStyle symbolFont{10, 600, 22, 0};
        } // namespace medium_disabled
        namespace medium_idle {
            inline constexpr double height = 24;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{2, 2, 2, 2};
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{10, 600, 22, 0};
        } // namespace medium_idle
        namespace xl_clicked {
            inline constexpr double height = 36;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{4, 4, 4, 4};
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
            inline constexpr Tint fill{&fillsVibrantSecondaryAlpha, 1};
        } // namespace xl_clicked
        namespace xl_disabled {
            inline constexpr double height = 36;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{4, 4, 4, 4};
            inline constexpr Tint symbol{&labelsVibrantTertiaryAlpha, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
        } // namespace xl_disabled
        namespace xl_idle {
            inline constexpr double height = 36;
            inline constexpr double width = 36;
            inline constexpr std::array<double, 4> padding{4, 4, 4, 4};
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
        } // namespace xl_idle
    } // namespace toolbarButtons
    namespace groupButtons {
        namespace medium_disabled {
            inline constexpr double width = 36;
            inline constexpr double height = 20;
            inline constexpr std::array<double, 4> padding{3, 7, 3, 7};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&labelsVibrantTertiaryAlpha, 1};
            inline constexpr TextStyle symbolFont{10, 600, 12, 0};
        } // namespace medium_disabled
        namespace medium_idle {
            inline constexpr double width = 36;
            inline constexpr double height = 20;
            inline constexpr std::array<double, 4> padding{3, 7, 3, 7};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{10, 600, 12, 0};
        } // namespace medium_idle
        namespace medium_selected {
            inline constexpr double width = 36;
            inline constexpr double height = 20;
            inline constexpr std::array<double, 4> padding{3, 7, 3, 7};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{10, 600, 12, 0};
            inline constexpr Tint fill{&fillsVibrantSecondaryAlpha, 1};
        } // namespace medium_selected
        namespace xl_disabled {
            inline constexpr double width = 30;
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{0, 5, 0, 5};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&labelsVibrantTertiaryAlpha, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
        } // namespace xl_disabled
        namespace xl_idle {
            inline constexpr double width = 30;
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{0, 5, 0, 5};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
        } // namespace xl_idle
        namespace xl_selected {
            inline constexpr double width = 30;
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{0, 5, 0, 5};
            inline constexpr double radius = 100;
            inline constexpr Tint symbol{&toolbarSymbol, 1};
            inline constexpr TextStyle symbolFont{13, 500, 22, 0};
            inline constexpr Tint fill{&fillsVibrantSecondaryAlpha, 1};
        } // namespace xl_selected
    } // namespace groupButtons
    namespace buttonGroups {
        namespace medium {
            inline constexpr std::array<double, 4> padding{2, 2, 2, 2};
            inline constexpr double spacing = 4;
            inline constexpr Tint divider{&controlFill, 0.051};
            inline constexpr double dividerWidth = 1;
            inline constexpr double dividerHeight = 12;
        } // namespace medium
        namespace xl {
            inline constexpr std::array<double, 4> padding{4, 4, 4, 4};
            inline constexpr double spacing = 6;
            inline constexpr Tint divider{&controlFill, 0.051};
            inline constexpr double dividerWidth = 1;
            inline constexpr double dividerHeight = 20;
        } // namespace xl
    } // namespace buttonGroups
} // namespace windowLooks
namespace sidebarLooks {
    namespace faint {
        inline constexpr Tint fill{&controlFill, 0.02};
        inline constexpr Tint title{&labelsTertiary, 1};
    } // namespace faint
    inline constexpr Tint inactiveSymbol{&labelsVibrantPrimary, 1};
    namespace large_folder {
        inline constexpr std::array<double, 4> padding{10, 10, 10, 6};
        inline constexpr double spacing = 5;
        inline constexpr double indent = 22;
        inline constexpr double disclosureWidth = 16;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 18, 0};
    } // namespace large_folder
    namespace large_header {
        inline constexpr double height = 43;
        inline constexpr std::array<double, 4> padding{18, 12, 9, 18};
        inline constexpr Tint title{&labelsSecondary, 1};
        inline constexpr TextStyle titleFont{13, 700, 16, 0};
        inline constexpr Tint detail{&labelsSecondary, 1};
        inline constexpr TextStyle detailFont{13, 500, 16, 0};
        inline constexpr double disclosureWidth = 24;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 14, 0};
    } // namespace large_header
    namespace large_image_default {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 5;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_image_default
    namespace large_image_disabled {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 5;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_image_disabled
    namespace large_image_selected {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 5;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_image_selected
    namespace large_symbol_default {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 6;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 24;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_symbol_default
    namespace large_symbol_disabled {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 6;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 24;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_symbol_disabled
    namespace large_symbol_selected {
        inline constexpr double height = 40;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{10, 10, 10, 8};
        inline constexpr double spacing = 6;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr TextStyle font{15, 500, 20, 0};
        inline constexpr Tint symbol{&accentsBlue, 1};
        inline constexpr double iconSize = 24;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace large_symbol_selected
    namespace medium_folder {
        inline constexpr std::array<double, 4> padding{8, 10, 8, 6};
        inline constexpr double spacing = 4;
        inline constexpr double indent = 22;
        inline constexpr double disclosureWidth = 16;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 18, 0};
    } // namespace medium_folder
    namespace medium_header {
        inline constexpr double height = 32;
        inline constexpr std::array<double, 4> padding{16.5, 12, 1.5, 16};
        inline constexpr Tint title{&labelsSecondary, 1};
        inline constexpr TextStyle titleFont{11, 700, 14, 0};
        inline constexpr Tint detail{&labelsPrimary, 0.45};
        inline constexpr TextStyle detailFont{11, 500, 14, 0};
        inline constexpr double disclosureWidth = 24;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 14, 0};
    } // namespace medium_header
    namespace medium_image_default {
        inline constexpr double height = 34;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 8};
        inline constexpr double spacing = 4;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr double iconSize = 18;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_image_default
    namespace medium_image_disabled {
        inline constexpr double height = 34;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 8};
        inline constexpr double spacing = 4;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr double iconSize = 18;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_image_disabled
    namespace medium_image_selected {
        inline constexpr double height = 34;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 8};
        inline constexpr double spacing = 4;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr double iconSize = 18;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_image_selected
    namespace medium_symbol_default {
        inline constexpr double height = 32;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 9};
        inline constexpr double spacing = 7;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_symbol_default
    namespace medium_symbol_disabled {
        inline constexpr double height = 32;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 9};
        inline constexpr double spacing = 7;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_symbol_disabled
    namespace medium_symbol_selected {
        inline constexpr double height = 32;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{8, 10, 8, 9};
        inline constexpr double spacing = 7;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&accentsBlue, 1};
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr Tint symbol{&accentsBlue, 1};
        inline constexpr double iconSize = 20;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace medium_symbol_selected
    namespace panel {
        inline constexpr double width = 240;
        inline constexpr double margin = 8;
        inline constexpr double radius = 18;
        inline constexpr std::string_view glass = "medium";
        inline constexpr Tint fill{&sidebarGlass, 1};
        inline constexpr std::array<double, 2> saturation{3.4, 1.6};
        inline constexpr Tint inactiveFill{&sidebarGlassInactive, 1};
        inline constexpr std::array<Shadow, 1> shadow{{{0, 10, 32, 0, 0x1A000000, false}}};
        inline constexpr std::array<double, 4> padding{10, 0, 10, 0};
        inline constexpr double controlsHeight = 32;
        inline constexpr double controlsInset = 10;
    } // namespace panel
    namespace small_folder {
        inline constexpr std::array<double, 4> padding{4, 10, 4, 6};
        inline constexpr double spacing = 4;
        inline constexpr double indent = 22;
        inline constexpr double disclosureWidth = 16;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 18, 0};
    } // namespace small_folder
    namespace small_header {
        inline constexpr double height = 34;
        inline constexpr std::array<double, 4> padding{15, 12, 5, 18};
        inline constexpr Tint title{&labelsSecondary, 1};
        inline constexpr TextStyle titleFont{11, 700, 14, 0};
        inline constexpr Tint detail{&labelsSecondary, 1};
        inline constexpr TextStyle detailFont{11, 500, 14, 0};
        inline constexpr double disclosureWidth = 24;
        inline constexpr Tint disclosure{&labelsTertiary, 1};
        inline constexpr TextStyle disclosureFont{11, 700, 14, 0};
    } // namespace small_header
    namespace small_image_default {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 4;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr double iconSize = 14;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_image_default
    namespace small_image_disabled {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 4;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr double iconSize = 14;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_image_disabled
    namespace small_image_selected {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 4;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr double iconSize = 14;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_image_selected
    namespace small_symbol_default {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 6;
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 16;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_symbol_default
    namespace small_symbol_disabled {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 6;
        inline constexpr double opacity = 0.5;
        inline constexpr Tint label{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr Tint symbol{&labelsVibrantPrimaryAlpha, 1};
        inline constexpr double iconSize = 16;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_symbol_disabled
    namespace small_symbol_selected {
        inline constexpr double height = 24;
        inline constexpr double inset = 10;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{4, 10, 4, 8};
        inline constexpr double spacing = 6;
        inline constexpr Tint fill{&controlFill, 0.04};
        inline constexpr double opacity = 1;
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr TextStyle font{11, 500, 16, 0};
        inline constexpr Tint symbol{&accentsBlue, 1};
        inline constexpr double iconSize = 16;
        inline constexpr Tint detail{&labelsVibrantTertiaryAlpha, 1};
    } // namespace small_symbol_selected
} // namespace sidebarLooks
namespace listLooks {
    namespace alternating {
        inline constexpr Tint fill{&fillsOpaqueQuaternary, 1};
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr Tint disclosure{&labelsSecondary, 1};
        inline constexpr Tint secondaryLabel{&labelsSecondary, 1};
    } // namespace alternating
    namespace columnHeader {
        namespace first_plain {
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{4, 0, 5, 0};
            inline constexpr std::array<double, 4> labelPadding{0, 6, 0, 48};
            inline constexpr Tint label{&labelsSecondary, 1};
            inline constexpr TextStyle font{11, 500, 14, 0};
            inline constexpr Tint border{&labelsQuinary, 1};
            inline constexpr double sortWidth = 0;
        } // namespace first_plain
        namespace first_selected {
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{4, 0, 5, 0};
            inline constexpr std::array<double, 4> labelPadding{0, 6, 0, 48};
            inline constexpr Tint label{&labelsPrimary, 1};
            inline constexpr TextStyle font{11, 700, 14, 0};
            inline constexpr Tint border{&labelsQuinary, 1};
            inline constexpr Tint sort{&labelsSecondary, 1};
            inline constexpr TextStyle sortFont{9, 500, 13, 0};
            inline constexpr double sortWidth = 13;
        } // namespace first_selected
        namespace middle_plain {
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{4, 0, 5, 0};
            inline constexpr std::array<double, 4> labelPadding{0, 6, 0, 8};
            inline constexpr Tint label{&labelsSecondary, 1};
            inline constexpr TextStyle font{11, 500, 14, 0};
            inline constexpr Tint border{&labelsQuinary, 1};
            inline constexpr Tint divider{&labelsQuaternary, 1};
            inline constexpr double sortWidth = 0;
        } // namespace middle_plain
        namespace middle_selected {
            inline constexpr double height = 28;
            inline constexpr std::array<double, 4> padding{4, 0, 5, 0};
            inline constexpr std::array<double, 4> labelPadding{0, 6, 0, 8};
            inline constexpr Tint label{&labelsPrimary, 1};
            inline constexpr TextStyle font{11, 700, 14, 0};
            inline constexpr Tint border{&labelsQuinary, 1};
            inline constexpr Tint divider{&labelsQuaternary, 1};
            inline constexpr Tint sort{&labelsSecondary, 1};
            inline constexpr TextStyle sortFont{9, 500, 13, 0};
            inline constexpr double sortWidth = 13;
        } // namespace middle_selected
    } // namespace columnHeader
    namespace groupTitle {
        inline constexpr std::array<double, 4> padding{32, 8, 7, 48};
        inline constexpr Tint label{&labelsSecondary, 1};
        inline constexpr TextStyle font{11, 600, 14, 0};
    } // namespace groupTitle
    namespace none {
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr Tint disclosure{&labelsSecondary, 1};
        inline constexpr Tint secondaryLabel{&labelsSecondary, 1};
    } // namespace none
    namespace row {
        inline constexpr double height = 20;
        inline constexpr double inset = 10;
        inline constexpr double trailingInset = 8;
        inline constexpr double radius = 8;
        inline constexpr std::array<double, 4> padding{0, 8, 0, 15};
        inline constexpr double spacing = 4;
        inline constexpr double iconSize = 18;
        inline constexpr TextStyle font{13, 500, 16, 0};
        inline constexpr double folderPadding = 5;
        inline constexpr double indent = 15;
        inline constexpr double disclosureWidth = 6;
        inline constexpr TextStyle disclosureFont{9, 700, 9, 0};
        inline constexpr double cellPadding = 8;
    } // namespace row
    namespace selected {
        inline constexpr Tint fill{&controlsTint, 1};
        inline constexpr Tint label{&labelsWhite, 1};
        inline constexpr Tint disclosure{&labelsWhite, 1};
        inline constexpr Tint secondaryLabel{&labelsWhite, 1};
    } // namespace selected
    namespace selectedInactive {
        inline constexpr Tint fill{&controlFill, 0.1412};
        inline constexpr Tint label{&labelsPrimary, 1};
        inline constexpr Tint disclosure{&labelsPrimary, 1};
        inline constexpr Tint secondaryLabel{&labelsPrimary, 1};
    } // namespace selectedInactive
} // namespace listLooks
namespace formLooks {
    inline constexpr std::array<double, 4> contentPadding{20, 20, 20, 20};
    inline constexpr double sectionSpacing = 10;
    inline constexpr double groupRadius = 12;
    inline constexpr Tint groupFill{&fillsOpaqueQuaternary, 1};
    inline constexpr std::array<double, 4> groupPadding{0, 10, 0, 10};
    inline constexpr double rowHeight = 42;
    inline constexpr std::array<double, 4> rowPadding{2, 0, 2, 0};
    inline constexpr std::array<double, 4> tallRowPadding{10, 0, 10, 0};
    inline constexpr double rowSpacing = 16;
    inline constexpr Tint divider{&labelsQuinary, 1};
    inline constexpr double dividerWidth = 1;
    inline constexpr Tint title{&labelsPrimary, 1};
    inline constexpr TextStyle titleFont{13, 500, 16, 0};
    inline constexpr Tint subtitle{&labelsSecondary, 1};
    inline constexpr TextStyle subtitleFont{11, 500, 14, 0};
    inline constexpr double titleSpacing = 2;
    inline constexpr double leadingSpacing = 10;
    inline constexpr double checkedSpacing = 6;
    inline constexpr double checkboxSpacing = 8;
    inline constexpr Tint detail{&labelsSecondary, 1};
    inline constexpr TextStyle detailFont{13, 500, 16, 0};
    inline constexpr double trailingSpacing = 8;
    inline constexpr Tint detailChevron{&labelsTertiary, 1};
    inline constexpr TextStyle detailChevronFont{13, 600, 16, 0};
    inline constexpr Tint chevron{&labelsPrimary, 1};
    inline constexpr TextStyle chevronFont{10, 600, 13, 0};
    inline constexpr double chevronWidth = 8;
    namespace icons {
        namespace large {
            inline constexpr double size = 26;
            inline constexpr double radius = 5;
            inline constexpr TextStyle symbolFont{14, 400, 20, 0};
            inline constexpr Tint symbol{&labelsWhite, 1};
            inline constexpr std::array<double, 2> gloss{0.2, 0};
            inline constexpr std::array<Shadow, 1> shadow{{{0, 0.5, 1.5, 0, 0x33000000, false}}};
        } // namespace large
        namespace small {
            inline constexpr double size = 20;
            inline constexpr double radius = 5;
            inline constexpr TextStyle symbolFont{11, 400, 11, 0};
            inline constexpr Tint symbol{&labelsWhite, 1};
            inline constexpr std::array<double, 2> gloss{0.2, 0};
            inline constexpr std::array<Shadow, 1> shadow{{{0, 0.5, 1.5, 0, 0x33000000, false}}};
        } // namespace small
    } // namespace icons
    inline constexpr double boxRadius = 12;
    inline constexpr Tint boxFill{&fillsOpaqueQuaternary, 0.5};
} // namespace formLooks

} // namespace WaveOS::Design

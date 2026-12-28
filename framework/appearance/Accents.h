#pragma once

#include <QColor>
#include <QString>
#include <climits>

namespace Accents {
struct Preset {
    const char *key;
    const char *light;
    const char *dark;
    const char *swatch;
    const char *legacy;
};

// Keep the Settings swatch separate from the adaptive light and dark theme colors.
inline constexpr Preset presets[] = {
    {"blue", "#007AFF", "#0A84FF", "#0b6ff5", "#0091ff"},
    {"purple", "#AF52DE", "#BF5AF2", "#812786", "#953d96"},
    {"pink", "#FF2D55", "#FF375F", "#e62d92", "#f74f9e"},
    {"red", "#FF3B30", "#FF453A", "#cb1d35", "#e0383e"},
    {"orange", "#FF9500", "#FF9F0A", "#e96f1c", "#f7821b"},
    {"yellow", "#FFCC00", "#FFD60A", "#f5c327", "#ffc600"},
    {"green", "#28CD41", "#30D158", "#5dc140", "#62ba46"},
    {"graphite", "#8E8E93", "#98989D", "#8c8c8c", "#989898"},
};

inline const Preset &named(const QString &key)
{
    for (const auto &preset : presets)
        if (key == QLatin1String(preset.key))
            return preset;
    return presets[0];
}

inline const Preset &nearest(const QColor &color)
{
    if (!color.isValid() || !color.alpha())
        return presets[0];
    const Preset *best = presets;
    int distance = INT_MAX;
    for (const auto &preset : presets) {
        for (const char *candidate : {preset.swatch, preset.light, preset.dark, preset.legacy}) {
            const QColor other(QString::fromLatin1(candidate));
            const int r = color.red() - other.red(), g = color.green() - other.green(), b = color.blue() - other.blue();
            const int d = r*r + g*g + b*b;
            if (d < distance) {
                best = &preset;
                distance = d;
            }
        }
    }
    return *best;
}
}

#include "Render.h"

#include <QImageReader>
#include <QJsonArray>
#include <QTransform>

#include <algorithm>
#include <cmath>

namespace
{
float smooth(float a, float b, float x)
{
    const float t = std::clamp((x - a) / (b - a), 0.0f, 1.0f);
    return t * t * (3 - 2 * t);
}

// The light and colour of one picture's edits, with its filter's laid on after.
struct Adjust {
    float exposure = 0, brilliance = 0, highlights = 0, shadows = 0, brightness = 0, contrast = 0, blackPoint = 0;
    float saturation = 0, vibrance = 0, warmth = 0, tint = 0;
    float mono = 0; // Black & White's intensity
    float monoTone = 0;
    bool any() const
    {
        return exposure || brilliance || highlights || shadows || brightness || contrast || blackPoint || saturation || vibrance
            || warmth || tint || mono;
    }
};

Adjust fromJson(const QJsonObject &a)
{
    Adjust r;
    r.exposure = float(a.value(QStringLiteral("exposure")).toDouble());
    r.brilliance = float(a.value(QStringLiteral("brilliance")).toDouble());
    r.highlights = float(a.value(QStringLiteral("highlights")).toDouble());
    r.shadows = float(a.value(QStringLiteral("shadows")).toDouble());
    r.brightness = float(a.value(QStringLiteral("brightness")).toDouble());
    r.contrast = float(a.value(QStringLiteral("contrast")).toDouble());
    r.blackPoint = float(a.value(QStringLiteral("blackPoint")).toDouble());
    r.saturation = float(a.value(QStringLiteral("saturation")).toDouble());
    r.vibrance = float(a.value(QStringLiteral("vibrance")).toDouble());
    r.warmth = float(a.value(QStringLiteral("warmth")).toDouble());
    r.tint = float(a.value(QStringLiteral("tint")).toDouble());
    r.mono = float(a.value(QStringLiteral("mono")).toDouble());
    r.monoTone = float(a.value(QStringLiteral("monoTone")).toDouble());
    return r;
}

// Photos' nine filters, as light and colour: three vivid, three dramatic, three black and white.
Adjust filterAdjust(const QString &name)
{
    Adjust f;
    if (name.startsWith(QLatin1String("vivid"))) {
        f.saturation = 0.35f;
        f.vibrance = 0.2f;
        f.contrast = 0.08f;
    } else if (name.startsWith(QLatin1String("dramatic"))) {
        f.contrast = 0.35f;
        f.saturation = -0.15f;
        f.shadows = -0.15f;
        f.highlights = -0.2f;
    } else if (name == QLatin1String("mono")) {
        f.mono = 1;
    } else if (name == QLatin1String("silvertone")) {
        f.mono = 1;
        f.monoTone = 0.25f;
        f.brightness = 0.06f;
        f.contrast = 0.12f;
    } else if (name == QLatin1String("noir")) {
        f.mono = 1;
        f.contrast = 0.55f;
        f.exposure = -0.12f;
    }
    if (name.endsWith(QLatin1String("Warm"))) {
        f.warmth = 0.35f;
    } else if (name.endsWith(QLatin1String("Cool"))) {
        f.warmth = -0.35f;
    }
    return f;
}

void adjustPixels(QImage &image, const Adjust &a)
{
    const float gain = std::pow(2.0f, a.exposure * 2);
    const float black = a.blackPoint * 0.15f;
    for (int y = 0; y < image.height(); ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            float r = qRed(line[x]) / 255.0f, g = qGreen(line[x]) / 255.0f, b = qBlue(line[x]) / 255.0f;
            r *= gain;
            g *= gain;
            b *= gain;
            // Warmer is redder and less blue; Tint goes from green to magenta.
            r *= 1 + 0.18f * a.warmth;
            b *= 1 - 0.18f * a.warmth;
            g *= 1 - 0.12f * a.tint;
            float lum = 0.2126f * r + 0.7152f * g + 0.0722f * b;
            // Brilliance lifts the dark parts and holds back the bright ones; Highlights and
            // Shadows each move their own end.
            float lift = a.highlights * 0.3f * smooth(0.5f, 1.0f, lum) + a.shadows * 0.3f * (1 - smooth(0.0f, 0.5f, lum))
                + a.brilliance * 0.22f * ((1 - smooth(0.0f, 0.55f, lum)) - 0.6f * smooth(0.6f, 1.0f, lum)) + a.brightness * 0.25f;
            r += lift;
            g += lift;
            b += lift;
            if (black != 0) {
                r = (r - black) / (1 - black);
                g = (g - black) / (1 - black);
                b = (b - black) / (1 - black);
            }
            r = (r - 0.5f) * (1 + a.contrast) + 0.5f;
            g = (g - 0.5f) * (1 + a.contrast) + 0.5f;
            b = (b - 0.5f) * (1 + a.contrast) + 0.5f;
            lum = 0.2126f * r + 0.7152f * g + 0.0722f * b;
            // Vibrance strengthens the colours that are weak, Saturation all of them.
            const float chroma = std::max({r, g, b}) - std::min({r, g, b});
            const float s = (1 + a.saturation) * (1 + a.vibrance * (1 - std::clamp(chroma * 1.5f, 0.0f, 1.0f)));
            r = lum + (r - lum) * s;
            g = lum + (g - lum) * s;
            b = lum + (b - lum) * s;
            if (a.mono > 0) {
                const float grey = 0.3f * r + 0.59f * g + 0.11f * b;
                const float gr = grey + a.monoTone * 0.04f, gb = grey + a.monoTone * 0.06f;
                r += (grey - r) * a.mono;
                g += (gr - g) * a.mono;
                b += (gb - b) * a.mono;
            }
            line[x] = qRgba(std::clamp(int(r * 255 + 0.5f), 0, 255), std::clamp(int(g * 255 + 0.5f), 0, 255),
                            std::clamp(int(b * 255 + 0.5f), 0, 255), qAlpha(line[x]));
        }
    }
}
}

bool Render::isEdited(const QJsonObject &edits)
{
    if (edits.value(QStringLiteral("rotate")).toInt() % 360 != 0 || edits.value(QStringLiteral("flip")).toBool()) {
        return true;
    }
    if (edits.contains(QStringLiteral("crop")) || !edits.value(QStringLiteral("filter")).toString().isEmpty()) {
        return true;
    }
    return fromJson(edits.value(QStringLiteral("adjust")).toObject()).any();
}

QImage Render::read(const QString &path, int bound)
{
    QImageReader reader(path);
    reader.setAutoTransform(true);
    QSize size = reader.size();
    if (bound > 0 && size.isValid() && qMax(size.width(), size.height()) > bound) {
        // The scaled size is the picture's own, before it is turned.
        reader.setScaledSize(size.scaled(bound, bound, Qt::KeepAspectRatio));
    }
    QImage image = reader.read();
    if (image.isNull() && bound > 0) {
        // Some readers cannot scale while reading.
        QImageReader again(path);
        again.setAutoTransform(true);
        image = again.read();
        if (!image.isNull() && qMax(image.width(), image.height()) > bound) {
            image = image.scaled(bound, bound, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        }
    }
    return image;
}

QImage Render::geometry(const QImage &oriented, const QJsonObject &edits, bool applyCrop)
{
    QImage image = oriented;
    const int turn = ((edits.value(QStringLiteral("rotate")).toInt() % 360) + 360) % 360;
    // Turned first, then mirrored left to right.
    if (turn != 0) {
        image = image.transformed(QTransform().rotate(turn));
    }
    if (edits.value(QStringLiteral("flip")).toBool()) {
        image = image.flipped(Qt::Horizontal);
    }
    const QJsonArray crop = edits.value(QStringLiteral("crop")).toArray();
    if (applyCrop && crop.size() == 4) {
        const QRect r(qRound(crop[0].toDouble() * image.width()), qRound(crop[1].toDouble() * image.height()),
                      qRound(crop[2].toDouble() * image.width()), qRound(crop[3].toDouble() * image.height()));
        const QRect inside = r.intersected(image.rect());
        if (inside.width() > 0 && inside.height() > 0) {
            image = image.copy(inside);
        }
    }
    return image;
}

QImage Render::colour(const QImage &source, const QJsonObject &edits)
{
    const Adjust user = fromJson(edits.value(QStringLiteral("adjust")).toObject());
    const QString filter = edits.value(QStringLiteral("filter")).toString();
    if (!user.any() && filter.isEmpty()) {
        return source;
    }
    QImage image = source.convertToFormat(source.hasAlphaChannel() ? QImage::Format_ARGB32 : QImage::Format_RGB32);
    if (user.any()) {
        adjustPixels(image, user);
    }
    if (!filter.isEmpty()) {
        adjustPixels(image, filterAdjust(filter));
    }
    return image;
}

QImage Render::apply(const QImage &oriented, const QJsonObject &edits, bool applyCrop)
{
    return colour(geometry(oriented, edits, applyCrop), edits);
}

QImage Render::load(const QString &path, int bound, const QJsonObject &edits, bool applyCrop)
{
    // A crop shows part of the picture larger: read more of it, so what is left is sharp.
    int readBound = bound;
    const QJsonArray crop = edits.value(QStringLiteral("crop")).toArray();
    if (bound > 0 && applyCrop && crop.size() == 4) {
        const double part = qMax(0.05, qMax(crop[2].toDouble(), crop[3].toDouble()));
        readBound = int(bound / part);
    }
    QImage image = read(path, readBound);
    if (image.isNull()) {
        return image;
    }
    image = apply(image, edits, applyCrop);
    if (bound > 0 && qMax(image.width(), image.height()) > bound * 1.2) {
        image = image.scaled(bound, bound, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return image;
}

QStringList Render::filters()
{
    return {QString(), QStringLiteral("vivid"), QStringLiteral("vividWarm"), QStringLiteral("vividCool"),
            QStringLiteral("dramatic"), QStringLiteral("dramaticWarm"), QStringLiteral("dramaticCool"),
            QStringLiteral("mono"), QStringLiteral("silvertone"), QStringLiteral("noir")};
}

QString Render::filterName(const QString &filter)
{
    static const QHash<QString, QString> names = {
        {QString(), QStringLiteral("Original")},
        {QStringLiteral("vivid"), QStringLiteral("Vivid")},
        {QStringLiteral("vividWarm"), QStringLiteral("Vivid Warm")},
        {QStringLiteral("vividCool"), QStringLiteral("Vivid Cool")},
        {QStringLiteral("dramatic"), QStringLiteral("Dramatic")},
        {QStringLiteral("dramaticWarm"), QStringLiteral("Dramatic Warm")},
        {QStringLiteral("dramaticCool"), QStringLiteral("Dramatic Cool")},
        {QStringLiteral("mono"), QStringLiteral("Mono")},
        {QStringLiteral("silvertone"), QStringLiteral("Silvertone")},
        {QStringLiteral("noir"), QStringLiteral("Noir")},
    };
    return names.value(filter);
}

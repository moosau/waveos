#pragma once

#include <QImage>
#include <QJsonObject>
#include <QSize>
#include <QString>
#include <QStringList>

// Photos' edits are kept apart from the picture, as Photos keeps them: the file is never
// changed, and what was done to it (turned, cropped, its light and colour adjusted, a
// filter) is a small description, drawn over the original wherever the picture is shown,
// until Revert to Original. These draw it.
namespace Render
{
// The edits, as kept: {"rotate": 0|90|180|270, "flip": bool, "crop": [x, y, w, h] (of the
// turned picture, from 0 to 1), "adjust": {name: -1..1}, "filter": name}.
bool isEdited(const QJsonObject &edits);

// The picture as it is to be seen: read at about `bound` pixels along its longer side (0:
// its full size), the right way up as its Exif says, with its edits drawn.
QImage load(const QString &path, int bound, const QJsonObject &edits, bool applyCrop = true);

// The picture read the right way up, at about `bound` pixels along its longer side.
QImage read(const QString &path, int bound);

// Edits drawn on a picture read the right way up: turned, cropped, adjusted, filtered.
QImage apply(const QImage &oriented, const QJsonObject &edits, bool applyCrop = true);

// Only the turning and the crop, and only the light and colour (for the editor, which turns
// and crops a small copy once and adjusts it as the sliders move).
QImage geometry(const QImage &oriented, const QJsonObject &edits, bool applyCrop);
QImage colour(const QImage &image, const QJsonObject &edits);

// The filters, in the order the editor shows them, and their names.
QStringList filters();
QString filterName(const QString &filter);
}

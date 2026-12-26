#pragma once

#include <QDateTime>
#include <QString>

// What a picture's Exif says of it, as Photos' Info shows it: when it was taken, with what,
// how, and where. Read from the picture's own bytes (a JPEG's APP1, a PNG's eXIf, a TIFF or
// a camera's raw file, which are TIFFs, and the Exif block a HEIC or WebP carries), with no
// library: only the first part of the file is read, so a library of thousands is read fast.
struct ExifInfo {
    bool valid = false;
    QDateTime taken;
    QString make;
    QString model;
    QString lens;
    double fNumber = 0;
    double exposure = 0; // seconds
    double focalLength = 0; // millimetres
    int iso = 0;
    bool hasLocation = false;
    double latitude = 0;
    double longitude = 0;
    double altitude = 0;
    int orientation = 1;
};

ExifInfo readExif(const QString &path);
// The Exif of bytes already read (the start of a file).
ExifInfo parseExif(const QByteArray &data);

// What an MP4 file's header says: its length, its picture's size, when it was
// made. Zero where it does not say.
struct MovieInfo {
    qint64 durationMs = 0;
    int width = 0;
    int height = 0;
    QDateTime created;
};

MovieInfo readMovie(const QString &path);

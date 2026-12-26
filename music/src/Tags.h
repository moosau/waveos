#pragma once

#include <QByteArray>
#include <QString>

// What a song file says of itself: its tags, its length, its artwork and its lyrics. Read
// from the file's own bytes with no library (WaveOS has no TagLib headers): ID3v2 (2.2 to
// 2.4) and ID3v1 in MP3s, Vorbis comments in FLAC, Ogg Vorbis and Opus, the atoms of
// MP4/M4A files, and RIFF INFO in WAVs. Only the parts that hold these are read.
struct Tags {
    bool valid = false;
    QString title;
    QString artist;
    QString album;
    QString albumArtist;
    QString genre;
    QString composer;
    int year = 0;
    int track = 0;
    int trackTotal = 0;
    int disc = 0;
    int discTotal = 0;
    bool compilation = false;
    qint64 durationMs = 0;
    int bitrate = 0; // kbit/s
    int sampleRate = 0;
    QString lyrics; // unsynchronised, as embedded
    QByteArray artwork; // the front cover's picture (JPEG or PNG)
    QString kind; // "MPEG audio file", "AAC audio file"...
};

// `withArtwork`: whether to keep the picture (a scan only needs it once an album).
Tags readTags(const QString &path, bool withArtwork = true);

#include "Tags.h"

#include <QFile>
#include <QFileInfo>
#include <QStringDecoder>
#include <QtEndian>

#include <cstring>

namespace
{
// ID3v1's genres by number (also what "(17)" in an ID3v2 genre, and an MP4's gnre, mean).
const char *const genres[] = {
    "Blues", "Classic Rock", "Country", "Dance", "Disco", "Funk", "Grunge", "Hip-Hop", "Jazz", "Metal", "New Age",
    "Oldies", "Other", "Pop", "R&B", "Rap", "Reggae", "Rock", "Techno", "Industrial", "Alternative", "Ska",
    "Death Metal", "Pranks", "Soundtrack", "Euro-Techno", "Ambient", "Trip-Hop", "Vocal", "Jazz+Funk", "Fusion",
    "Trance", "Classical", "Instrumental", "Acid", "House", "Game", "Sound Clip", "Gospel", "Noise", "Alternative Rock",
    "Bass", "Soul", "Punk", "Space", "Meditative", "Instrumental Pop", "Instrumental Rock", "Ethnic", "Gothic",
    "Darkwave", "Techno-Industrial", "Electronic", "Pop-Folk", "Eurodance", "Dream", "Southern Rock", "Comedy", "Cult",
    "Gangsta", "Top 40", "Christian Rap", "Pop/Funk", "Jungle", "Native American", "Cabaret", "New Wave", "Psychedelic",
    "Rave", "Showtunes", "Trailer", "Lo-Fi", "Tribal", "Acid Punk", "Acid Jazz", "Polka", "Retro", "Musical",
    "Rock & Roll", "Hard Rock", "Folk", "Folk-Rock", "National Folk", "Swing", "Fast Fusion", "Bebop", "Latin",
    "Revival", "Celtic", "Bluegrass", "Avantgarde", "Gothic Rock", "Progressive Rock", "Psychedelic Rock",
    "Symphonic Rock", "Slow Rock", "Big Band", "Chorus", "Easy Listening", "Acoustic", "Humour", "Speech", "Chanson",
    "Opera", "Chamber Music", "Sonata", "Symphony", "Booty Bass", "Primus", "Porn Groove", "Satire", "Slow Jam", "Club",
    "Tango", "Samba", "Folklore", "Ballad", "Power Ballad", "Rhythmic Soul", "Freestyle", "Duet", "Punk Rock",
    "Drum Solo", "A Cappella", "Euro-House", "Dance Hall",
};
constexpr int genreCount = int(sizeof(genres) / sizeof(genres[0]));

QString genreByNumber(int n)
{
    return n >= 0 && n < genreCount ? QString::fromLatin1(genres[n]) : QString();
}

quint32 be32(const char *p)
{
    const auto *u = reinterpret_cast<const uchar *>(p);
    return quint32(u[0]) << 24 | u[1] << 16 | u[2] << 8 | u[3];
}
quint32 le32(const char *p)
{
    const auto *u = reinterpret_cast<const uchar *>(p);
    return quint32(u[3]) << 24 | u[2] << 16 | u[1] << 8 | u[0];
}
quint32 synchsafe(const char *p)
{
    const auto *u = reinterpret_cast<const uchar *>(p);
    return (u[0] & 0x7F) << 21 | (u[1] & 0x7F) << 14 | (u[2] & 0x7F) << 7 | (u[3] & 0x7F);
}

// "3/12" into 3 and 12.
void numberPair(const QString &text, int &number, int &total)
{
    const QStringList parts = text.split(QLatin1Char('/'));
    bool ok = false;
    const int n = parts.value(0).trimmed().toInt(&ok);
    if (ok && n > 0) {
        number = n;
    }
    const int t = parts.value(1).trimmed().toInt(&ok);
    if (ok && t > 0) {
        total = t;
    }
}

int yearOf(const QString &text)
{
    const int y = text.left(4).toInt();
    return y > 0 && y < 3000 ? y : 0;
}

void setIfEmpty(QString &field, const QString &value)
{
    if (field.isEmpty()) {
        field = value.trimmed();
    }
}

// ---- ID3v2 ----------------------------------------------------------------------------

QString decodeText(const QByteArray &data, int encoding)
{
    switch (encoding) {
    case 1:
    case 2: {
        QByteArray bytes = data;
        auto decoder = encoding == 1 ? QStringDecoder(QStringDecoder::Utf16, QStringDecoder::Flag::Default)
                                     : QStringDecoder(QStringDecoder::Utf16BE);
        if (encoding == 1 && !(bytes.startsWith("\xFF\xFE") || bytes.startsWith("\xFE\xFF"))) {
            decoder = QStringDecoder(QStringDecoder::Utf16LE);
        }
        return decoder.decode(bytes);
    }
    case 3:
        return QString::fromUtf8(data);
    default:
        return QString::fromLatin1(data);
    }
}

// Where a string of this encoding ends (its NUL), from `from`; -1 if it does not.
int terminator(const QByteArray &data, int from, int encoding)
{
    if (encoding == 1 || encoding == 2) {
        for (int i = from; i + 1 < data.size(); i += 2) {
            if (data[i] == 0 && data[i + 1] == 0) {
                return i;
            }
        }
        return -1;
    }
    return data.indexOf('\0', from);
}

QString textFrame(const QByteArray &frame)
{
    if (frame.isEmpty()) {
        return {};
    }
    const int encoding = uchar(frame[0]);
    QString text = decodeText(frame.mid(1), encoding);
    // ID3v2.4 lists several values separated by NULs; the first is kept.
    const int nul = text.indexOf(QChar(0));
    if (nul >= 0) {
        QStringList values = text.split(QChar(0), Qt::SkipEmptyParts);
        text = values.join(QStringLiteral(", "));
    }
    return text.trimmed();
}

QString genreText(QString g)
{
    // "(17)", "(17)Rock", "17": ID3v1's numbers.
    if (g.startsWith(QLatin1Char('('))) {
        const int close = g.indexOf(QLatin1Char(')'));
        const QString rest = g.mid(close + 1).trimmed();
        if (!rest.isEmpty()) {
            return rest;
        }
        bool ok = false;
        const int n = g.mid(1, close - 1).toInt(&ok);
        if (ok) {
            return genreByNumber(n);
        }
    }
    bool ok = false;
    const int n = g.toInt(&ok);
    return ok ? genreByNumber(n) : g;
}

QByteArray unsynchronise(const QByteArray &data)
{
    QByteArray out;
    out.reserve(data.size());
    for (int i = 0; i < data.size(); ++i) {
        out.append(data[i]);
        if (uchar(data[i]) == 0xFF && i + 1 < data.size() && data[i + 1] == 0) {
            ++i;
        }
    }
    return out;
}

void parseId3v2(const QByteArray &tag, Tags &t, bool withArtwork)
{
    if (tag.size() < 10 || !tag.startsWith("ID3")) {
        return;
    }
    const int major = uchar(tag[3]);
    const int flags = uchar(tag[5]);
    QByteArray body = tag.mid(10);
    if (major <= 3 && (flags & 0x80)) {
        body = unsynchronise(body);
    }
    int at = 0;
    if (flags & 0x40) {
        if (major == 3 && body.size() >= 4) {
            at = 4 + int(be32(body.constData()));
        } else if (major == 4 && body.size() >= 4) {
            at = int(synchsafe(body.constData()));
        }
    }
    const int idSize = major == 2 ? 3 : 4;
    const int headSize = major == 2 ? 6 : 10;
    bool pictureFound = false;
    while (at + headSize <= body.size()) {
        const QByteArray id = body.mid(at, idSize);
        if (id.isEmpty() || id[0] == 0) {
            break;
        }
        int size;
        int frameFlags = 0;
        if (major == 2) {
            const auto *u = reinterpret_cast<const uchar *>(body.constData() + at + 3);
            size = u[0] << 16 | u[1] << 8 | u[2];
        } else if (major == 4) {
            size = int(synchsafe(body.constData() + at + 4));
            frameFlags = uchar(body[at + 9]);
        } else {
            size = int(be32(body.constData() + at + 4));
            frameFlags = uchar(body[at + 9]);
        }
        if (size <= 0 || at + headSize + size > body.size()) {
            break;
        }
        QByteArray frame = body.mid(at + headSize, size);
        at += headSize + size;
        if (major == 4) {
            if (frameFlags & 0x0C) {
                continue; // compressed or encrypted
            }
            if (frameFlags & 0x01) {
                frame = frame.mid(4);
            }
            if (frameFlags & 0x02) {
                frame = unsynchronise(frame);
            }
        } else if (major == 3 && (frameFlags & 0xC0)) {
            continue;
        }
        if (id == "TIT2" || id == "TT2") {
            setIfEmpty(t.title, textFrame(frame));
        } else if (id == "TPE1" || id == "TP1") {
            setIfEmpty(t.artist, textFrame(frame));
        } else if (id == "TALB" || id == "TAL") {
            setIfEmpty(t.album, textFrame(frame));
        } else if (id == "TPE2" || id == "TP2") {
            setIfEmpty(t.albumArtist, textFrame(frame));
        } else if (id == "TCON" || id == "TCO") {
            setIfEmpty(t.genre, genreText(textFrame(frame)));
        } else if (id == "TCOM" || id == "TCM") {
            setIfEmpty(t.composer, textFrame(frame));
        } else if (id == "TYER" || id == "TYE" || id == "TDRC" || id == "TDOR" || id == "TORY") {
            if (!t.year) {
                t.year = yearOf(textFrame(frame));
            }
        } else if (id == "TRCK" || id == "TRK") {
            numberPair(textFrame(frame), t.track, t.trackTotal);
        } else if (id == "TPOS" || id == "TPA") {
            numberPair(textFrame(frame), t.disc, t.discTotal);
        } else if (id == "TCMP" || id == "TCP") {
            t.compilation = textFrame(frame) == QLatin1String("1");
        } else if (id == "TLEN" || id == "TLE") {
            if (!t.durationMs) {
                t.durationMs = textFrame(frame).toLongLong();
            }
        } else if ((id == "USLT" || id == "ULT") && frame.size() > 4 && t.lyrics.isEmpty()) {
            const int encoding = uchar(frame[0]);
            const int end = terminator(frame, 4, encoding);
            if (end >= 0) {
                const int start = end + ((encoding == 1 || encoding == 2) ? 2 : 1);
                t.lyrics = decodeText(frame.mid(start), encoding).trimmed();
            }
        } else if (withArtwork && (id == "APIC" || id == "PIC") && frame.size() > 4) {
            const int encoding = uchar(frame[0]);
            int pos = 1;
            if (id == "APIC") {
                const int mimeEnd = frame.indexOf('\0', 1);
                if (mimeEnd < 0) {
                    continue;
                }
                pos = mimeEnd + 1;
            } else {
                pos = 4;
            }
            const int type = pos < frame.size() ? uchar(frame[pos]) : 0;
            const int descEnd = terminator(frame, pos + 1, encoding);
            if (descEnd < 0) {
                continue;
            }
            const int dataAt = descEnd + ((encoding == 1 || encoding == 2) ? 2 : 1);
            // The front cover (3) first; any other picture if there is none.
            if (type == 3 || !pictureFound) {
                t.artwork = frame.mid(dataAt);
                pictureFound = type == 3;
            }
        }
    }
}

void parseId3v1(const QByteArray &tag, Tags &t)
{
    if (tag.size() != 128 || !tag.startsWith("TAG")) {
        return;
    }
    const auto field = [&tag](int from, int length) {
        QByteArray bytes = tag.mid(from, length);
        const int nul = bytes.indexOf('\0');
        if (nul >= 0) {
            bytes.truncate(nul);
        }
        return QString::fromLatin1(bytes).trimmed();
    };
    setIfEmpty(t.title, field(3, 30));
    setIfEmpty(t.artist, field(33, 30));
    setIfEmpty(t.album, field(63, 30));
    if (!t.year) {
        t.year = yearOf(field(93, 4));
    }
    if (tag[125] == 0 && tag[126] != 0 && !t.track) {
        t.track = uchar(tag[126]);
    }
    if (t.genre.isEmpty()) {
        t.genre = genreByNumber(uchar(tag[127]));
    }
}

// ---- MPEG audio -----------------------------------------------------------------------

void mpegLength(QFile &file, qint64 audioStart, qint64 audioEnd, Tags &t)
{
    file.seek(audioStart);
    const QByteArray head = file.read(64 * 1024);
    for (int i = 0; i + 4 <= head.size(); ++i) {
        const auto *u = reinterpret_cast<const uchar *>(head.constData() + i);
        if (u[0] != 0xFF || (u[1] & 0xE0) != 0xE0) {
            continue;
        }
        const int version = (u[1] >> 3) & 3; // 3: MPEG1, 2: MPEG2, 0: MPEG2.5
        const int layer = (u[1] >> 1) & 3; // 1: III, 2: II, 3: I
        const int bitrateIndex = u[2] >> 4;
        const int rateIndex = (u[2] >> 2) & 3;
        if (version == 1 || layer == 0 || bitrateIndex == 0 || bitrateIndex == 15 || rateIndex == 3) {
            continue;
        }
        static const int rates[] = {44100, 48000, 32000};
        const int sampleRate = rates[rateIndex] / (version == 3 ? 1 : version == 2 ? 2 : 4);
        static const int v1l1[] = {0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448};
        static const int v1l2[] = {0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384};
        static const int v1l3[] = {0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320};
        static const int v2l1[] = {0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256};
        static const int v2l23[] = {0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160};
        int bitrate;
        if (version == 3) {
            bitrate = layer == 3 ? v1l1[bitrateIndex] : layer == 2 ? v1l2[bitrateIndex] : v1l3[bitrateIndex];
        } else {
            bitrate = layer == 3 ? v2l1[bitrateIndex] : v2l23[bitrateIndex];
        }
        const int samples = layer == 3 ? 384 : (layer == 1 && version != 3) ? 576 : 1152;
        const bool mono = (u[3] >> 6) == 3;
        t.sampleRate = sampleRate;
        // A Xing or Info header (VBR, and LAME's CBR) counts the frames; so does VBRI.
        const int sideInfo = version == 3 ? (mono ? 17 : 32) : (mono ? 9 : 17);
        const int xing = i + 4 + sideInfo;
        qint64 frames = 0;
        if (xing + 12 <= head.size() && (head.mid(xing, 4) == "Xing" || head.mid(xing, 4) == "Info")) {
            const quint32 flags = be32(head.constData() + xing + 4);
            if (flags & 1) {
                frames = be32(head.constData() + xing + 8);
            }
        } else if (i + 36 + 18 <= head.size() && head.mid(i + 36, 4) == "VBRI") {
            frames = be32(head.constData() + i + 36 + 14);
        }
        if (frames <= 0 && sampleRate > 0 && audioEnd - audioStart < 200LL * 1024 * 1024) {
            // No header counts them (as GStreamer's LAME writes none): the frames are
            // counted, each one's length from its own header, so a variable bitrate is
            // timed right too.
            file.seek(audioStart + i);
            const QByteArray audio = file.read(audioEnd - audioStart - i);
            const auto *a = reinterpret_cast<const uchar *>(audio.constData());
            qint64 at = 0;
            int misses = 0;
            while (at + 4 <= audio.size() && misses < 4096) {
                const int v = (a[at + 1] >> 3) & 3, l = (a[at + 1] >> 1) & 3, b = a[at + 2] >> 4, r = (a[at + 2] >> 2) & 3;
                if (a[at] != 0xFF || (a[at + 1] & 0xE0) != 0xE0 || v != version || l != layer || b == 0 || b == 15 || r != rateIndex) {
                    ++at;
                    ++misses;
                    continue;
                }
                int kbps;
                if (version == 3) {
                    kbps = layer == 3 ? v1l1[b] : layer == 2 ? v1l2[b] : v1l3[b];
                } else {
                    kbps = layer == 3 ? v2l1[b] : v2l23[b];
                }
                const int pad = (a[at + 2] >> 1) & 1;
                const int length = layer == 3 ? (12 * kbps * 1000 / sampleRate + pad) * 4
                                              : (layer == 1 && version != 3 ? 72 : 144) * kbps * 1000 / sampleRate + pad;
                if (length <= 4) {
                    break;
                }
                ++frames;
                at += length;
            }
        }
        if (frames > 0 && sampleRate > 0) {
            t.durationMs = frames * samples * 1000 / sampleRate;
            t.bitrate = t.durationMs > 0 ? int((audioEnd - audioStart) * 8 / t.durationMs) : bitrate;
        } else {
            t.bitrate = bitrate;
            if (!t.durationMs && bitrate > 0) {
                t.durationMs = (audioEnd - (audioStart + i)) * 8 / bitrate;
            }
        }
        return;
    }
}

// ---- Vorbis comments (FLAC, Ogg) and FLAC's picture -------------------------------------

void flacPicture(const QByteArray &block, Tags &t)
{
    if (block.size() < 32) {
        return;
    }
    const int type = int(be32(block.constData()));
    int at = 4;
    const int mimeLength = int(be32(block.constData() + at));
    at += 4 + mimeLength;
    if (at + 4 > block.size()) {
        return;
    }
    const int descLength = int(be32(block.constData() + at));
    at += 4 + descLength + 16;
    if (at + 4 > block.size()) {
        return;
    }
    const int length = int(be32(block.constData() + at));
    at += 4;
    if (length <= 0 || at + length > block.size()) {
        return;
    }
    if (t.artwork.isEmpty() || type == 3) {
        t.artwork = block.mid(at, length);
    }
}

void vorbisComments(const QByteArray &data, Tags &t, bool withArtwork)
{
    if (data.size() < 8) {
        return;
    }
    int at = 0;
    const int vendor = int(le32(data.constData()));
    at = 4 + vendor;
    if (at + 4 > data.size()) {
        return;
    }
    const int count = int(le32(data.constData() + at));
    at += 4;
    for (int i = 0; i < count && at + 4 <= data.size(); ++i) {
        const int length = int(le32(data.constData() + at));
        at += 4;
        if (length < 0 || at + length > data.size()) {
            return;
        }
        const QByteArray entry = data.mid(at, length);
        at += length;
        const int eq = entry.indexOf('=');
        if (eq <= 0) {
            continue;
        }
        const QByteArray key = entry.left(eq).toUpper();
        if (key == "METADATA_BLOCK_PICTURE") {
            if (withArtwork) {
                flacPicture(QByteArray::fromBase64(entry.mid(eq + 1)), t);
            }
            continue;
        }
        if (key == "COVERART") {
            if (withArtwork && t.artwork.isEmpty()) {
                t.artwork = QByteArray::fromBase64(entry.mid(eq + 1));
            }
            continue;
        }
        const QString value = QString::fromUtf8(entry.mid(eq + 1)).trimmed();
        if (key == "TITLE") {
            setIfEmpty(t.title, value);
        } else if (key == "ARTIST") {
            setIfEmpty(t.artist, value);
        } else if (key == "ALBUM") {
            setIfEmpty(t.album, value);
        } else if (key == "ALBUMARTIST" || key == "ALBUM ARTIST") {
            setIfEmpty(t.albumArtist, value);
        } else if (key == "GENRE") {
            setIfEmpty(t.genre, value);
        } else if (key == "COMPOSER") {
            setIfEmpty(t.composer, value);
        } else if (key == "DATE" || key == "YEAR" || key == "ORIGINALDATE") {
            if (!t.year) {
                t.year = yearOf(value);
            }
        } else if (key == "TRACKNUMBER") {
            numberPair(value, t.track, t.trackTotal);
        } else if (key == "TRACKTOTAL" || key == "TOTALTRACKS") {
            t.trackTotal = value.toInt();
        } else if (key == "DISCNUMBER") {
            numberPair(value, t.disc, t.discTotal);
        } else if (key == "DISCTOTAL" || key == "TOTALDISCS") {
            t.discTotal = value.toInt();
        } else if (key == "COMPILATION") {
            t.compilation = value == QLatin1String("1");
        } else if ((key == "LYRICS" || key == "UNSYNCEDLYRICS") && t.lyrics.isEmpty()) {
            t.lyrics = value;
        }
    }
}

void readFlac(QFile &file, qint64 from, Tags &t, bool withArtwork)
{
    file.seek(from + 4);
    for (int guard = 0; guard < 64; ++guard) {
        const QByteArray head = file.read(4);
        if (head.size() < 4) {
            return;
        }
        const bool last = uchar(head[0]) & 0x80;
        const int type = uchar(head[0]) & 0x7F;
        const qint64 length = qint64(uchar(head[1])) << 16 | uchar(head[2]) << 8 | uchar(head[3]);
        if (type == 0 && length >= 18) {
            const QByteArray info = file.read(length);
            const auto *u = reinterpret_cast<const uchar *>(info.constData());
            const int rate = u[10] << 12 | u[11] << 4 | u[12] >> 4;
            const quint64 total = quint64(u[13] & 0x0F) << 32 | quint64(u[14]) << 24 | u[15] << 16 | u[16] << 8 | u[17];
            t.sampleRate = rate;
            if (rate > 0) {
                t.durationMs = qint64(total * 1000 / rate);
            }
        } else if (type == 4) {
            vorbisComments(file.read(length), t, withArtwork);
        } else if (type == 6 && withArtwork) {
            flacPicture(file.read(length), t);
        } else {
            file.seek(file.pos() + length);
        }
        if (last) {
            break;
        }
    }
    if (t.durationMs > 0) {
        t.bitrate = int(file.size() * 8 / t.durationMs);
    }
}

// The packets of an Ogg stream's first pages, up to the comment packet.
void readOgg(QFile &file, Tags &t, bool withArtwork)
{
    file.seek(0);
    QList<QByteArray> packets;
    QByteArray current;
    qint64 read = 0;
    while (packets.size() < 2 && read < 32 * 1024 * 1024) {
        const QByteArray header = file.read(27);
        if (header.size() < 27 || !header.startsWith("OggS")) {
            break;
        }
        const int segments = uchar(header[26]);
        const QByteArray table = file.read(segments);
        read += 27 + segments;
        for (int s = 0; s < segments; ++s) {
            const int lace = uchar(table[s]);
            current += file.read(lace);
            read += lace;
            if (lace < 255) {
                packets.append(current);
                current.clear();
                if (packets.size() >= 2) {
                    break;
                }
            }
        }
    }
    if (packets.isEmpty()) {
        return;
    }
    int preSkip = 0;
    int rate = 0;
    const QByteArray &id = packets[0];
    bool opus = false;
    if (id.startsWith("\x01vorbis") && id.size() >= 16) {
        rate = int(le32(id.constData() + 12));
        t.kind = QStringLiteral("Ogg Vorbis audio file");
    } else if (id.startsWith("OpusHead") && id.size() >= 12) {
        opus = true;
        rate = 48000;
        preSkip = uchar(id[10]) | uchar(id[11]) << 8;
        t.kind = QStringLiteral("Opus audio file");
    }
    if (packets.size() >= 2) {
        const QByteArray &c = packets[1];
        if (c.startsWith("\x03vorbis")) {
            vorbisComments(c.mid(7), t, withArtwork);
        } else if (c.startsWith("OpusTags")) {
            vorbisComments(c.mid(8), t, withArtwork);
        }
    }
    // The length: the last page's granule position.
    const qint64 tail = qMin<qint64>(file.size(), 64 * 1024);
    file.seek(file.size() - tail);
    const QByteArray end = file.read(tail);
    const int last = end.lastIndexOf("OggS");
    if (last >= 0 && last + 14 <= end.size() && rate > 0) {
        qint64 granule = 0;
        std::memcpy(&granule, end.constData() + last + 6, 8);
        granule = qFromLittleEndian(granule);
        if (granule > 0) {
            t.sampleRate = opus ? 48000 : rate;
            t.durationMs = (granule - preSkip) * 1000 / rate;
            t.bitrate = t.durationMs > 0 ? int(file.size() * 8 / t.durationMs) : 0;
        }
    }
}

// ---- MP4 ------------------------------------------------------------------------------

void mp4Item(const QByteArray &type, const QByteArray &item, Tags &t, bool withArtwork)
{
    // Its 'data' box: type indicator, locale, value.
    int at = 0;
    while (at + 16 <= item.size()) {
        const int size = int(be32(item.constData() + at));
        if (size < 16 || at + size > item.size()) {
            return;
        }
        if (item.mid(at + 4, 4) == "data") {
            const int kind = int(be32(item.constData() + at + 8)) & 0xFFFFFF;
            const QByteArray value = item.mid(at + 16, size - 16);
            const QString text = QString::fromUtf8(value).trimmed();
            const QByteArray name = type;
            if (name == "\xA9nam") {
                setIfEmpty(t.title, text);
            } else if (name == "\xA9" "ART") {
                setIfEmpty(t.artist, text);
            } else if (name == "\xA9" "alb") {
                setIfEmpty(t.album, text);
            } else if (name == "aART") {
                setIfEmpty(t.albumArtist, text);
            } else if (name == "\xA9gen") {
                setIfEmpty(t.genre, text);
            } else if (name == "gnre" && value.size() >= 2 && t.genre.isEmpty()) {
                t.genre = genreByNumber((uchar(value[0]) << 8 | uchar(value[1])) - 1);
            } else if (name == "\xA9wrt") {
                setIfEmpty(t.composer, text);
            } else if (name == "\xA9" "day") {
                if (!t.year) {
                    t.year = yearOf(text);
                }
            } else if (name == "trkn" && value.size() >= 6) {
                t.track = uchar(value[2]) << 8 | uchar(value[3]);
                t.trackTotal = uchar(value[4]) << 8 | uchar(value[5]);
            } else if (name == "disk" && value.size() >= 6) {
                t.disc = uchar(value[2]) << 8 | uchar(value[3]);
                t.discTotal = uchar(value[4]) << 8 | uchar(value[5]);
            } else if (name == "cpil" && !value.isEmpty()) {
                t.compilation = value[0] != 0;
            } else if (name == "\xA9lyr") {
                setIfEmpty(t.lyrics, text);
            } else if (name == "covr" && withArtwork && t.artwork.isEmpty() && (kind == 13 || kind == 14 || kind == 0)) {
                t.artwork = value;
            }
            return;
        }
        at += size;
    }
}

void walkMp4(QFile &file, qint64 from, qint64 end, Tags &t, bool withArtwork, int depth)
{
    qint64 at = from;
    while (at + 8 <= end && depth < 8) {
        file.seek(at);
        const QByteArray head = file.read(16);
        if (head.size() < 8) {
            return;
        }
        quint64 size = be32(head.constData());
        const QByteArray type = head.mid(4, 4);
        qint64 body = at + 8;
        if (size == 1 && head.size() >= 16) {
            size = quint64(be32(head.constData() + 8)) << 32 | be32(head.constData() + 12);
            body = at + 16;
        } else if (size == 0) {
            size = quint64(end - at);
        }
        if (size < 8) {
            return;
        }
        const qint64 next = at + qint64(size);
        if (type == "moov" || type == "udta" || type == "ilst" || type == "trak" || type == "mdia") {
            walkMp4(file, body, qMin(next, end), t, withArtwork, depth + 1);
        } else if (type == "meta") {
            // A full box: four bytes of version and flags first (most writers).
            file.seek(body);
            const QByteArray peek = file.read(8);
            const bool full = peek.size() == 8 && peek.mid(4, 4) != "hdlr" && be32(peek.constData()) == 0;
            walkMp4(file, body + (full ? 4 : 0), qMin(next, end), t, withArtwork, depth + 1);
        } else if (type == "mvhd") {
            file.seek(body);
            const QByteArray box = file.read(32);
            if (box.size() >= 4) {
                // The 64-bit form runs to byte 32; a shorter box is cut off and says nothing.
                quint32 scale = 0;
                quint64 length = 0;
                if (box[0] == 0 && box.size() >= 20) {
                    scale = be32(box.constData() + 12);
                    length = be32(box.constData() + 16);
                } else if (box[0] == 1 && box.size() >= 32) {
                    scale = be32(box.constData() + 20);
                    length = quint64(be32(box.constData() + 24)) << 32 | be32(box.constData() + 28);
                }
                if (scale > 0) {
                    t.durationMs = qint64(length * 1000 / scale);
                }
            }
        } else if (type == "mdhd") {
            file.seek(body);
            const QByteArray box = file.read(24);
            if (box.size() >= 16 && box[0] == 0) {
                t.sampleRate = int(be32(box.constData() + 12));
            }
        } else if (depth >= 1 && size < 64 * 1024 * 1024 && (uchar(type[0]) == 0xA9 || type == "aART" || type == "trkn" || type == "disk"
                                       || type == "gnre" || type == "cpil" || type == "covr")) {
            file.seek(body);
            mp4Item(type, file.read(next - body), t, withArtwork);
        }
        at = next;
    }
}

// ---- WAV ------------------------------------------------------------------------------

void readWav(QFile &file, Tags &t, bool withArtwork)
{
    file.seek(12);
    int byteRate = 0;
    while (true) {
        const QByteArray head = file.read(8);
        if (head.size() < 8) {
            break;
        }
        const QByteArray id = head.left(4);
        const qint64 size = le32(head.constData() + 4);
        const qint64 body = file.pos();
        if (id == "fmt ") {
            const QByteArray fmt = file.read(qMin<qint64>(size, 16));
            if (fmt.size() >= 12) {
                t.sampleRate = int(le32(fmt.constData() + 4));
                byteRate = int(le32(fmt.constData() + 8));
            }
        } else if (id == "data") {
            if (byteRate > 0) {
                t.durationMs = size * 1000 / byteRate;
                t.bitrate = byteRate * 8 / 1000;
            }
        } else if (id == "LIST" && size < 1024 * 1024) {
            const QByteArray list = file.read(size);
            if (list.startsWith("INFO")) {
                int at = 4;
                while (at + 8 <= list.size()) {
                    const QByteArray key = list.mid(at, 4);
                    // A chunk running past the list, or a length with its top bit set, ends
                    // the reading rather than looking outside it.
                    const quint32 length = le32(list.constData() + at + 4);
                    if (length > quint32(list.size() - at - 8)) {
                        break;
                    }
                    const int size = int(length);
                    QByteArray value = list.mid(at + 8, size);
                    const int nul = value.indexOf('\0');
                    if (nul >= 0) {
                        value.truncate(nul);
                    }
                    const QString text = QString::fromUtf8(value).trimmed();
                    if (key == "INAM") setIfEmpty(t.title, text);
                    else if (key == "IART") setIfEmpty(t.artist, text);
                    else if (key == "IPRD") setIfEmpty(t.album, text);
                    else if (key == "IGNR") setIfEmpty(t.genre, text);
                    else if (key == "ICRD" && !t.year) t.year = yearOf(text);
                    else if (key == "ITRK" || key == "IPRT") numberPair(text, t.track, t.trackTotal);
                    at += 8 + size + (size & 1);
                }
            }
        } else if ((id == "id3 " || id == "ID3 ") && size < 32 * 1024 * 1024) {
            parseId3v2(file.read(size), t, withArtwork);
        }
        file.seek(body + size + (size & 1));
    }
}
}

Tags readTags(const QString &path, bool withArtwork)
{
    Tags t;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return t;
    }
    const qint64 size = file.size();
    QByteArray start = file.read(10);
    qint64 audioStart = 0;
    if (start.startsWith("ID3") && start.size() == 10) {
        qint64 tagSize = 10 + synchsafe(start.constData() + 6) + ((uchar(start[5]) & 0x10) ? 10 : 0);
        file.seek(0);
        parseId3v2(file.read(tagSize), t, withArtwork);
        audioStart = tagSize;
        file.seek(audioStart);
        start = file.read(10);
    }
    const QString suffix = QFileInfo(path).suffix().toLower();
    if (start.startsWith("fLaC")) {
        t.kind = QStringLiteral("FLAC audio file");
        readFlac(file, audioStart, t, withArtwork);
    } else if (start.startsWith("OggS")) {
        readOgg(file, t, withArtwork);
    } else if (start.mid(4, 4) == "ftyp") {
        t.kind = suffix == QLatin1String("m4a") || suffix == QLatin1String("mp4") ? QStringLiteral("AAC audio file") : QStringLiteral("MPEG-4 audio file");
        walkMp4(file, 0, size, t, withArtwork, 0);
        if (t.durationMs > 0) {
            t.bitrate = int(size * 8 / t.durationMs);
        }
    } else if (start.startsWith("RIFF")) {
        t.kind = QStringLiteral("WAV audio file");
        readWav(file, t, withArtwork);
    } else {
        // MPEG audio, after the ID3v2 tag if there was one; ID3v1 in its last 128 bytes.
        t.kind = QStringLiteral("MPEG audio file");
        qint64 audioEnd = size;
        if (size > 128) {
            file.seek(size - 128);
            const QByteArray v1 = file.read(128);
            if (v1.startsWith("TAG")) {
                parseId3v1(v1, t);
                audioEnd -= 128;
            }
        }
        mpegLength(file, audioStart, audioEnd, t);
    }
    t.valid = true;
    return t;
}

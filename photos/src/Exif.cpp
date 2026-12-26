#include "Exif.h"

#include <QFile>
#include <QTimeZone>

#include <cmath>
#include <cstring>

namespace
{
// How much of a file is read for its Exif: a JPEG's APP1 comes first and is at most 64 KB; a
// HEIC's or a raw file's Exif is near the start.
constexpr qint64 headSize = 512 * 1024;

// A TIFF block (the Exif's body), read with its byte order and every offset checked.
class Tiff
{
public:
    explicit Tiff(const QByteArray &data)
        : m_data(data)
    {
        if (m_data.size() < 8) {
            return;
        }
        if (m_data.startsWith("II")) {
            m_little = true;
        } else if (m_data.startsWith("MM")) {
            m_little = false;
        } else {
            return;
        }
        m_ok = u16(2) == 42;
    }

    bool ok() const { return m_ok; }

    quint16 u16(qint64 at) const
    {
        if (at < 0 || at + 2 > m_data.size()) {
            return 0;
        }
        const auto *p = reinterpret_cast<const uchar *>(m_data.constData() + at);
        return m_little ? quint16(p[0] | p[1] << 8) : quint16(p[0] << 8 | p[1]);
    }
    quint32 u32(qint64 at) const
    {
        if (at < 0 || at + 4 > m_data.size()) {
            return 0;
        }
        const auto *p = reinterpret_cast<const uchar *>(m_data.constData() + at);
        return m_little ? quint32(p[0] | p[1] << 8 | p[2] << 16 | quint32(p[3]) << 24)
                        : quint32(quint32(p[0]) << 24 | p[1] << 16 | p[2] << 8 | p[3]);
    }

    struct Entry {
        quint16 tag = 0;
        quint16 type = 0;
        quint32 count = 0;
        qint64 valueAt = 0; // where the value is: in the entry, or at its offset
    };

    // The entries of the IFD at `at`.
    QList<Entry> ifd(qint64 at) const
    {
        QList<Entry> entries;
        const int n = u16(at);
        if (at <= 0 || n <= 0 || n > 1000) {
            return entries;
        }
        for (int i = 0; i < n; ++i) {
            const qint64 e = at + 2 + qint64(i) * 12;
            if (e + 12 > m_data.size()) {
                break;
            }
            Entry entry;
            entry.tag = u16(e);
            entry.type = u16(e + 2);
            entry.count = u32(e + 4);
            const qint64 bytes = qint64(typeSize(entry.type)) * entry.count;
            entry.valueAt = bytes <= 4 ? e + 8 : u32(e + 8);
            entries.append(entry);
        }
        return entries;
    }

    QString string(const Entry &e) const
    {
        if (e.valueAt < 0 || e.valueAt + e.count > m_data.size()) {
            return {};
        }
        QByteArray bytes = m_data.mid(e.valueAt, e.count);
        const int nul = bytes.indexOf('\0');
        if (nul >= 0) {
            bytes.truncate(nul);
        }
        return QString::fromUtf8(bytes).trimmed();
    }
    double rational(const Entry &e, int index = 0) const
    {
        const qint64 at = e.valueAt + qint64(index) * 8;
        if (e.type == 5) {
            const quint32 d = u32(at + 4);
            return d ? double(u32(at)) / d : 0;
        }
        if (e.type == 10) {
            const qint32 d = qint32(u32(at + 4));
            return d ? double(qint32(u32(at))) / d : 0;
        }
        // Some writers use floating point (FLOAT, DOUBLE) where Exif says RATIONAL.
        if (e.type == 11) {
            const quint32 bits = u32(e.valueAt + qint64(index) * 4);
            float f;
            std::memcpy(&f, &bits, 4);
            return f;
        }
        if (e.type == 12) {
            const qint64 d = e.valueAt + qint64(index) * 8;
            const quint64 bits = m_little ? (quint64(u32(d + 4)) << 32 | u32(d)) : (quint64(u32(d)) << 32 | u32(d + 4));
            double v;
            std::memcpy(&v, &bits, 8);
            return v;
        }
        return number(e);
    }
    double number(const Entry &e) const
    {
        switch (e.type) {
        case 3:
            return u16(e.valueAt);
        case 4:
        case 9:
            return u32(e.valueAt);
        case 5:
        case 10:
        case 11:
        case 12:
            return rational(e);
        default:
            return 0;
        }
    }

private:
    static int typeSize(quint16 type)
    {
        switch (type) {
        case 3:
        case 8:
            return 2;
        case 4:
        case 9:
        case 11:
            return 4;
        case 5:
        case 10:
        case 12:
            return 8;
        default:
            return 1;
        }
    }

    QByteArray m_data;
    bool m_little = true;
    bool m_ok = false;
};

// "2024:05:20 14:03:11" (the time where it was taken, which Exif keeps without a zone).
QDateTime exifDate(const QString &text)
{
    QDateTime when = QDateTime::fromString(text.left(19), QStringLiteral("yyyy:MM:dd HH:mm:ss"));
    if (!when.isValid()) {
        when = QDateTime::fromString(text.left(19), QStringLiteral("yyyy-MM-dd HH:mm:ss"));
    }
    if (when.isValid() && when.date().year() < 1900) {
        return {};
    }
    return when;
}

ExifInfo parseTiff(const QByteArray &body)
{
    ExifInfo info;
    const Tiff tiff(body);
    if (!tiff.ok()) {
        return info;
    }
    info.valid = true;
    qint64 exifAt = 0;
    qint64 gpsAt = 0;
    QString changed;
    for (const auto &e : tiff.ifd(tiff.u32(4))) {
        switch (e.tag) {
        case 0x010F:
            info.make = tiff.string(e);
            break;
        case 0x0110:
            info.model = tiff.string(e);
            break;
        case 0x0112:
            info.orientation = int(tiff.number(e));
            break;
        case 0x0132:
            changed = tiff.string(e);
            break;
        case 0x8769:
            exifAt = tiff.u32(e.valueAt);
            break;
        case 0x8825:
            gpsAt = tiff.u32(e.valueAt);
            break;
        }
    }
    QString original;
    QString digitized;
    for (const auto &e : tiff.ifd(exifAt)) {
        switch (e.tag) {
        case 0x9003:
            original = tiff.string(e);
            break;
        case 0x9004:
            digitized = tiff.string(e);
            break;
        case 0x829A:
            info.exposure = tiff.rational(e);
            break;
        case 0x829D:
            info.fNumber = tiff.rational(e);
            break;
        case 0x8827:
            info.iso = int(tiff.number(e));
            break;
        case 0x920A:
            info.focalLength = tiff.rational(e);
            break;
        case 0xA434:
            info.lens = tiff.string(e);
            break;
        }
    }
    for (const QString &text : {original, digitized, changed}) {
        if (!text.isEmpty()) {
            info.taken = exifDate(text);
            if (info.taken.isValid()) {
                break;
            }
        }
    }
    if (gpsAt > 0) {
        QChar latRef, lonRef;
        double lat = -1000, lon = -1000;
        int altRef = 0;
        for (const auto &e : tiff.ifd(gpsAt)) {
            switch (e.tag) {
            case 1:
                latRef = tiff.string(e).isEmpty() ? QChar() : tiff.string(e).at(0);
                break;
            case 2:
                if (e.count >= 3) {
                    lat = tiff.rational(e, 0) + tiff.rational(e, 1) / 60 + tiff.rational(e, 2) / 3600;
                }
                break;
            case 3:
                lonRef = tiff.string(e).isEmpty() ? QChar() : tiff.string(e).at(0);
                break;
            case 4:
                if (e.count >= 3) {
                    lon = tiff.rational(e, 0) + tiff.rational(e, 1) / 60 + tiff.rational(e, 2) / 3600;
                }
                break;
            case 5:
                altRef = int(tiff.number(e));
                break;
            case 6:
                info.altitude = tiff.rational(e);
                break;
            }
        }
        if (lat > -1000 && lon > -1000 && std::isfinite(lat) && std::isfinite(lon) && !(lat == 0 && lon == 0)) {
            info.hasLocation = true;
            info.latitude = latRef == QLatin1Char('S') ? -lat : lat;
            info.longitude = lonRef == QLatin1Char('W') ? -lon : lon;
            if (altRef == 1) {
                info.altitude = -info.altitude;
            }
        }
    }
    return info;
}

// A JPEG's APP1 Exif segment, walking its markers.
QByteArray jpegExif(const QByteArray &data)
{
    qint64 at = 2;
    while (at + 4 <= data.size()) {
        if (uchar(data[at]) != 0xFF) {
            return {};
        }
        const uchar marker = uchar(data[at + 1]);
        if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7) || marker == 0x01) {
            at += 2;
            continue;
        }
        if (marker == 0xDA || marker == 0xD9) {
            return {};
        }
        const int length = uchar(data[at + 2]) << 8 | uchar(data[at + 3]);
        if (marker == 0xE1 && data.mid(at + 4, 6) == QByteArray("Exif\0\0", 6)) {
            return data.mid(at + 10, length - 8);
        }
        at += 2 + length;
    }
    return {};
}

// A PNG's eXIf chunk.
QByteArray pngExif(const QByteArray &data)
{
    qint64 at = 8;
    while (at + 8 <= data.size()) {
        const quint32 length = quint32(uchar(data[at])) << 24 | uchar(data[at + 1]) << 16 | uchar(data[at + 2]) << 8 | uchar(data[at + 3]);
        const QByteArray type = data.mid(at + 4, 4);
        if (type == "eXIf") {
            return data.mid(at + 8, length);
        }
        if (type == "IDAT" || type == "IEND") {
            return {};
        }
        at += 12 + length;
    }
    return {};
}
}

ExifInfo parseExif(const QByteArray &data)
{
    if (data.startsWith("\xFF\xD8")) {
        return parseTiff(jpegExif(data));
    }
    if (data.startsWith("\x89PNG")) {
        return parseTiff(pngExif(data));
    }
    if (data.startsWith("II*") || data.startsWith("MM\0*")) {
        return parseTiff(data);
    }
    // HEIC, AVIF, WebP and others carry the Exif block somewhere near the start: the TIFF
    // header after "Exif\0\0" (HEIC, AVIF), or right after WebP's EXIF chunk header.
    const qint64 marker = data.indexOf(QByteArray("Exif\0\0", 6));
    if (marker >= 0) {
        return parseTiff(data.mid(marker + 6));
    }
    if (data.startsWith("RIFF") && data.mid(8, 4) == "WEBP") {
        const qint64 chunk = data.indexOf("EXIF");
        if (chunk >= 0) {
            return parseTiff(data.mid(chunk + 8));
        }
    }
    return {};
}

ExifInfo readExif(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return parseExif(file.read(headSize));
}

namespace
{
quint32 be32(const uchar *p)
{
    return quint32(p[0]) << 24 | p[1] << 16 | p[2] << 8 | p[3];
}
quint64 be64(const uchar *p)
{
    return quint64(be32(p)) << 32 | be32(p + 4);
}

// The boxes of an MP4 file, walked from the start of `from` up to `end`.
void walk(QFile &file, qint64 from, qint64 end, MovieInfo &info, int depth)
{
    qint64 at = from;
    while (at + 8 <= end && depth < 6) {
        file.seek(at);
        uchar head[16];
        if (file.read(reinterpret_cast<char *>(head), 8) != 8) {
            return;
        }
        quint64 size = be32(head);
        const QByteArray type(reinterpret_cast<const char *>(head + 4), 4);
        qint64 body = at + 8;
        if (size == 1) {
            if (file.read(reinterpret_cast<char *>(head + 8), 8) != 8) {
                return;
            }
            size = be64(head + 8);
            body = at + 16;
        } else if (size == 0) {
            size = quint64(end - at);
        }
        if (size < 8) {
            return;
        }
        const qint64 next = at + qint64(size);
        if (type == "moov" || type == "trak") {
            walk(file, body, qMin(next, end), info, depth + 1);
        } else if (type == "mvhd") {
            const QByteArray box = file.read(qMin<qint64>(size, 64));
            const auto *p = reinterpret_cast<const uchar *>(box.constData());
            if (box.size() >= 32) {
                const bool wide = p[0] == 1;
                const quint64 created = wide ? be64(p + 4) : be32(p + 4);
                const quint32 scale = wide ? be32(p + 20) : be32(p + 12);
                const quint64 length = wide ? be64(p + 24) : be32(p + 16);
                if (scale > 0) {
                    info.durationMs = qint64(length * 1000 / scale);
                }
                // Seconds since 1904, in UTC.
                const qint64 epoch = qint64(created) - 2082844800LL;
                if (created > 0 && epoch > 0) {
                    info.created = QDateTime::fromSecsSinceEpoch(epoch, QTimeZone::UTC).toLocalTime();
                }
            }
        } else if (type == "tkhd") {
            const QByteArray box = file.read(qMin<qint64>(size, 100));
            const auto *p = reinterpret_cast<const uchar *>(box.constData());
            const int at84 = p && box.size() > 0 && p[0] == 1 ? 88 : 76;
            if (box.size() >= at84 + 8) {
                const int w = int(be32(p + at84) >> 16);
                const int h = int(be32(p + at84 + 4) >> 16);
                if (w > 0 && h > 0 && info.width == 0) {
                    info.width = w;
                    info.height = h;
                }
            }
        }
        at = next;
    }
}
}

MovieInfo readMovie(const QString &path)
{
    MovieInfo info;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return info;
    }
    walk(file, 0, file.size(), info, 0);
    return info;
}

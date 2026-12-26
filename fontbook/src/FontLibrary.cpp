#include "FontLibrary.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QLocale>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

#include <fontconfig/fontconfig.h>
#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_SFNT_NAMES_H
#include FT_TRUETYPE_IDS_H
#include FT_FONT_FORMATS_H
#include FT_MULTIPLE_MASTERS_H

#include <algorithm>

namespace
{
QString fcString(FcPattern *pattern, const char *object, int n = 0)
{
    FcChar8 *value = nullptr;
    if (FcPatternGetString(pattern, object, n, &value) == FcResultMatch && value) {
        return QString::fromUtf8(reinterpret_cast<const char *>(value));
    }
    return QString();
}
int fcInt(FcPattern *pattern, const char *object, int fallback)
{
    int value = fallback;
    FcPatternGetInteger(pattern, object, 0, &value);
    return value;
}

// The character a family's tile shows: "Aa" for a font with Latin letters, otherwise the
// first letter of the first script it has, as Font Book shows क for a Devanagari font.
QString sampleFor(FcCharSet *charset)
{
    if (!charset) {
        return QStringLiteral("Aa");
    }
    if (FcCharSetHasChar(charset, 'A') && FcCharSetHasChar(charset, 'a')) {
        return QStringLiteral("Aa");
    }
    static const char32_t candidates[] = {
        0x0411, 0x03A9, 0x0915, 0x0995, 0x0A15, 0x0A95, 0x0B15, 0x0B85, 0x0C05, 0x0C85, 0x0D05, 0x0D85,
        0x0639, 0x05D0, 0x0E01, 0x0E81, 0x0F40, 0x1000, 0x10D0, 0x0531, 0x12A0, 0x1780, 0x6F22, 0x3042,
        0xB3D9, 0x1401, 0x2800, 0x1F600, 0x2211, 0x2665, 0x263A,
    };
    for (const char32_t c : candidates) {
        if (FcCharSetHasChar(charset, c)) {
            return QString::fromUcs4(&c, 1);
        }
    }
    // Any letter it has.
    FcChar32 map[FC_CHARSET_MAP_SIZE];
    FcChar32 next = 0;
    for (FcChar32 page = FcCharSetFirstPage(charset, map, &next); page != FC_CHARSET_DONE; page = FcCharSetNextPage(charset, map, &next)) {
        for (int i = 0; i < FC_CHARSET_MAP_SIZE; ++i) {
            for (int bit = 0; bit < 32; ++bit) {
                if (map[i] & (1u << bit)) {
                    const char32_t c = page + i * 32 + bit;
                    if (c > 0x20 && QChar::isPrint(c) && !QChar::isSpace(c)) {
                        return QString::fromUcs4(&c, 1);
                    }
                }
            }
        }
    }
    return QStringLiteral("Aa");
}

// A name from a font's name table, in English where it has one.
QString sfntName(FT_Face face, FT_UShort id)
{
    const FT_UInt count = FT_Get_Sfnt_Name_Count(face);
    QString mac;
    for (FT_UInt i = 0; i < count; ++i) {
        FT_SfntName name;
        if (FT_Get_Sfnt_Name(face, i, &name) != 0 || name.name_id != id) {
            continue;
        }
        if (name.platform_id == TT_PLATFORM_MICROSOFT && (name.language_id == TT_MS_LANGID_ENGLISH_UNITED_STATES || name.language_id == 0)) {
            QString text;
            for (FT_UInt j = 0; j + 1 < name.string_len; j += 2) {
                text.append(QChar((name.string[j] << 8) | name.string[j + 1]));
            }
            return text.trimmed();
        }
        if (name.platform_id == TT_PLATFORM_MACINTOSH && mac.isEmpty()) {
            mac = QString::fromLatin1(reinterpret_cast<const char *>(name.string), int(name.string_len)).trimmed();
        }
    }
    return mac;
}

QStringList userFolders()
{
    return {
        QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/fonts"),
        QDir::homePath() + QStringLiteral("/.fonts"),
    };
}
bool isUserFile(const QString &file)
{
    const QString canonical = QFileInfo(file).absoluteFilePath();
    for (const QString &folder : userFolders()) {
        if (canonical.startsWith(folder + QLatin1Char('/'))) {
            return true;
        }
    }
    return false;
}

QString nameOfLanguage(const QString &code)
{
    const QLocale locale(code);
    if (locale.language() == QLocale::C) {
        return code;
    }
    return QLocale::languageToString(locale.language());
}
}

FontLibrary::FontLibrary(QObject *parent)
    : QObject(parent)
{
    FcInit();
    reload();
}

QVariantList FontLibrary::families() const
{
    return m_families;
}

int FontLibrary::typefaceCount() const
{
    return m_typefaces;
}

QString FontLibrary::language() const
{
    const QString name = QLocale::system().name();
    return name.section(QLatin1Char('_'), 0, 0);
}

QString FontLibrary::languageName() const
{
    return QLocale::languageToString(QLocale::system().language());
}

QString FontLibrary::userFontFolder() const
{
    return userFolders().constFirst();
}

bool FontLibrary::busy() const
{
    return m_busy;
}

void FontLibrary::reload()
{
    FcInitBringUptoDate();
    FcPattern *pattern = FcPatternCreate();
    FcObjectSet *objects = FcObjectSetBuild(FC_FAMILY, FC_STYLE, FC_FULLNAME, FC_FILE, FC_INDEX, FC_WEIGHT, FC_SLANT, FC_SPACING,
                                            FC_LANG, FC_CHARSET, FC_FONTFORMAT, FC_VARIABLE, static_cast<char *>(nullptr));
    FcFontSet *set = FcFontList(nullptr, pattern, objects);
    FcObjectSetDestroy(objects);
    FcPatternDestroy(pattern);

    struct Family {
        QVariantList styles;
        QStringList seen;
        bool mono = true;
        bool allUser = true;
        bool anyUser = false;
        QString sample;
        QStringList languages;
    };
    QMap<QString, Family> found;
    const QString systemLanguage = language();
    int typefaces = 0;
    for (int i = 0; set && i < set->nfont; ++i) {
        FcPattern *font = set->fonts[i];
        const QString family = fcString(font, FC_FAMILY);
        const QString file = fcString(font, FC_FILE);
        if (family.isEmpty() || file.isEmpty()) {
            continue;
        }
        // A variable font is listed once for the font and once for each named instance;
        // its instances are its typefaces.
        FcBool variable = FcFalse;
        if (FcPatternGetBool(font, FC_VARIABLE, 0, &variable) == FcResultMatch && variable) {
            continue;
        }
        const QString style = fcString(font, FC_STYLE);
        Family &entry = found[family];
        if (entry.seen.contains(style)) {
            continue;
        }
        entry.seen.append(style);
        const bool user = isUserFile(file);
        const int weight = fcInt(font, FC_WEIGHT, FC_WEIGHT_REGULAR);
        const int slant = fcInt(font, FC_SLANT, FC_SLANT_ROMAN);
        entry.styles.append(QVariantMap{
            {QStringLiteral("style"), style},
            {QStringLiteral("fullName"), fcString(font, FC_FULLNAME).isEmpty() ? family + QLatin1Char(' ') + style : fcString(font, FC_FULLNAME)},
            {QStringLiteral("file"), file},
            {QStringLiteral("index"), fcInt(font, FC_INDEX, 0)},
            {QStringLiteral("weight"), weight},
            {QStringLiteral("italic"), slant != FC_SLANT_ROMAN},
            {QStringLiteral("user"), user},
        });
        entry.mono = entry.mono && fcInt(font, FC_SPACING, FC_PROPORTIONAL) >= FC_MONO;
        entry.allUser = entry.allUser && user;
        entry.anyUser = entry.anyUser || user;
        ++typefaces;
        // The tile's character and the languages, from its regular typeface (or its first).
        const bool regular = weight == FC_WEIGHT_REGULAR && slant == FC_SLANT_ROMAN;
        if (entry.sample.isEmpty() || regular) {
            FcCharSet *charset = nullptr;
            FcPatternGetCharSet(font, FC_CHARSET, 0, &charset);
            entry.sample = sampleFor(charset);
            FcLangSet *langs = nullptr;
            if (FcPatternGetLangSet(font, FC_LANG, 0, &langs) == FcResultMatch && langs) {
                entry.languages.clear();
                if (FcLangSetHasLang(langs, reinterpret_cast<const FcChar8 *>(systemLanguage.toUtf8().constData())) != FcLangDifferentLang) {
                    entry.languages.append(systemLanguage);
                }
            }
        }
    }
    if (set) {
        FcFontSetDestroy(set);
    }

    QStringList names = found.keys();
    std::sort(names.begin(), names.end(), [](const QString &a, const QString &b) {
        return QString::localeAwareCompare(a, b) < 0;
    });
    QVariantList list;
    for (const QString &name : std::as_const(names)) {
        Family &entry = found[name];
        // Regular first, then by weight, upright before italic, as Font Book lists them.
        std::sort(entry.styles.begin(), entry.styles.end(), [](const QVariant &a, const QVariant &b) {
            const QVariantMap x = a.toMap(), y = b.toMap();
            const int wx = x.value(QStringLiteral("weight")).toInt(), wy = y.value(QStringLiteral("weight")).toInt();
            const bool rx = wx == FC_WEIGHT_REGULAR && !x.value(QStringLiteral("italic")).toBool();
            const bool ry = wy == FC_WEIGHT_REGULAR && !y.value(QStringLiteral("italic")).toBool();
            if (rx != ry) {
                return rx;
            }
            if (wx != wy) {
                return wx < wy;
            }
            return !x.value(QStringLiteral("italic")).toBool() && y.value(QStringLiteral("italic")).toBool();
        });
        list.append(QVariantMap{
            {QStringLiteral("family"), name},
            {QStringLiteral("styles"), entry.styles},
            {QStringLiteral("count"), entry.styles.size()},
            {QStringLiteral("user"), entry.allUser},
            {QStringLiteral("anyUser"), entry.anyUser},
            {QStringLiteral("mono"), entry.mono},
            {QStringLiteral("sample"), entry.sample},
            {QStringLiteral("inLanguage"), !entry.languages.isEmpty()},
        });
        // Fonts installed since Font Book started are not known to Qt yet.
        if (entry.anyUser) {
            for (const QVariant &style : std::as_const(entry.styles)) {
                registerFile(style.toMap().value(QStringLiteral("file")).toString());
            }
        }
    }
    m_families = list;
    m_typefaces = typefaces;
    Q_EMIT familiesChanged();
}

QString FontLibrary::registerFile(const QString &file)
{
    if (m_registered.contains(file)) {
        return m_registered.value(file);
    }
    QString family;
    // Qt already has the fonts that were there when it started.
    const int id = QFontDatabase::addApplicationFont(file);
    if (id >= 0) {
        family = QFontDatabase::applicationFontFamilies(id).value(0);
    }
    m_registered.insert(file, family);
    return family;
}

QVariantMap FontLibrary::info(const QString &file, int index) const
{
    QVariantMap result;
    FT_Library library = nullptr;
    if (FT_Init_FreeType(&library) != 0) {
        return result;
    }
    FT_Face face = nullptr;
    if (FT_New_Face(library, QFile::encodeName(file).constData(), index, &face) == 0) {
        const QString format = QString::fromLatin1(FT_Get_Font_Format(face));
        QString kind = format;
        if (format == QLatin1String("TrueType")) {
            kind = file.endsWith(QLatin1String(".otf"), Qt::CaseInsensitive) ? QStringLiteral("OpenType TrueType") : QStringLiteral("TrueType");
        } else if (format == QLatin1String("CFF")) {
            kind = QStringLiteral("OpenType PostScript");
        } else if (format == QLatin1String("Type 1")) {
            kind = QStringLiteral("PostScript Type 1");
        }
        if (FT_HAS_MULTIPLE_MASTERS(face)) {
            kind += QStringLiteral(" (Variable)");
        }
        result = {
            {QStringLiteral("family"), QString::fromUtf8(face->family_name)},
            {QStringLiteral("style"), QString::fromUtf8(face->style_name)},
            {QStringLiteral("fullName"), sfntName(face, TT_NAME_ID_FULL_NAME)},
            {QStringLiteral("postScriptName"), QString::fromLatin1(FT_Get_Postscript_Name(face))},
            {QStringLiteral("kind"), kind},
            {QStringLiteral("version"), sfntName(face, TT_NAME_ID_VERSION_STRING)},
            {QStringLiteral("uniqueName"), sfntName(face, TT_NAME_ID_UNIQUE_ID)},
            {QStringLiteral("designer"), sfntName(face, TT_NAME_ID_DESIGNER)},
            {QStringLiteral("manufacturer"), sfntName(face, TT_NAME_ID_MANUFACTURER)},
            {QStringLiteral("copyright"), sfntName(face, TT_NAME_ID_COPYRIGHT)},
            {QStringLiteral("trademark"), sfntName(face, TT_NAME_ID_TRADEMARK)},
            {QStringLiteral("license"), sfntName(face, TT_NAME_ID_LICENSE)},
            {QStringLiteral("description"), sfntName(face, TT_NAME_ID_DESCRIPTION)},
            {QStringLiteral("glyphs"), int(face->num_glyphs)},
        };
        FT_Done_Face(face);
    }
    FT_Done_FreeType(library);

    // The languages it covers, from fontconfig.
    FcPattern *pattern = FcFreeTypeQuery(reinterpret_cast<const FcChar8 *>(QFile::encodeName(file).constData()), index, nullptr, nullptr);
    QStringList languages;
    if (pattern) {
        FcLangSet *langs = nullptr;
        if (FcPatternGetLangSet(pattern, FC_LANG, 0, &langs) == FcResultMatch && langs) {
            FcStrSet *codes = FcLangSetGetLangs(langs);
            FcStrList *iterator = FcStrListCreate(codes);
            QSet<QString> names;
            while (FcChar8 *code = FcStrListNext(iterator)) {
                const QString name = nameOfLanguage(QString::fromUtf8(reinterpret_cast<const char *>(code)).section(QLatin1Char('-'), 0, 0));
                if (!name.isEmpty() && name.at(0).isUpper()) {
                    names.insert(name);
                }
            }
            FcStrListDone(iterator);
            FcStrSetDestroy(codes);
            languages = names.values();
            std::sort(languages.begin(), languages.end());
        }
        FcPatternDestroy(pattern);
    }
    result.insert(QStringLiteral("languages"), languages);
    result.insert(QStringLiteral("location"), file);
    result.insert(QStringLiteral("user"), isUserFile(file));
    result.insert(QStringLiteral("size"), QFileInfo(file).size());
    return result;
}

QVariantList FontLibrary::repertoire(const QString &file, int index, int limit) const
{
    QVariantList codes;
    FcPattern *pattern = FcFreeTypeQuery(reinterpret_cast<const FcChar8 *>(QFile::encodeName(file).constData()), index, nullptr, nullptr);
    if (!pattern) {
        return codes;
    }
    FcCharSet *charset = nullptr;
    if (FcPatternGetCharSet(pattern, FC_CHARSET, 0, &charset) == FcResultMatch && charset) {
        FcChar32 map[FC_CHARSET_MAP_SIZE];
        FcChar32 next = 0;
        for (FcChar32 page = FcCharSetFirstPage(charset, map, &next); page != FC_CHARSET_DONE && codes.size() < limit;
             page = FcCharSetNextPage(charset, map, &next)) {
            for (int i = 0; i < FC_CHARSET_MAP_SIZE && codes.size() < limit; ++i) {
                for (int bit = 0; bit < 32 && codes.size() < limit; ++bit) {
                    if (map[i] & (1u << bit)) {
                        const char32_t c = page + i * 32 + bit;
                        // Only what draws: not spaces nor control characters.
                        if (c > 0x20 && !(c >= 0x7F && c < 0xA0) && QChar::isPrint(c)) {
                            codes.append(int(c));
                        }
                    }
                }
            }
        }
    }
    FcPatternDestroy(pattern);
    return codes;
}

QVariantMap FontLibrary::openFile(const QString &path)
{
    QVariantMap result{{QStringLiteral("ok"), false}, {QStringLiteral("path"), path}};
    const QString file = path.startsWith(QLatin1String("file:")) ? QUrl(path).toLocalFile() : path;
    const QVariantList checked = validate({file});
    const QVariantMap check = checked.value(0).toMap();
    result.insert(QStringLiteral("problems"), check.value(QStringLiteral("problems")));
    result.insert(QStringLiteral("warnings"), check.value(QStringLiteral("warnings")));
    result.insert(QStringLiteral("file"), file);
    result.insert(QStringLiteral("fileName"), QFileInfo(file).fileName());

    // Every typeface in the file (a collection has several).
    FT_Library library = nullptr;
    if (FT_Init_FreeType(&library) != 0) {
        return result;
    }
    FT_Face face = nullptr;
    QVariantList styles;
    QString family;
    int faces = 1;
    for (int i = 0; i < faces; ++i) {
        if (FT_New_Face(library, QFile::encodeName(file).constData(), i, &face) != 0) {
            break;
        }
        faces = int(face->num_faces);
        if (family.isEmpty()) {
            family = QString::fromUtf8(face->family_name);
        }
        styles.append(QVariantMap{
            {QStringLiteral("style"), QString::fromUtf8(face->style_name)},
            {QStringLiteral("family"), QString::fromUtf8(face->family_name)},
            {QStringLiteral("index"), i},
        });
        FT_Done_Face(face);
    }
    FT_Done_FreeType(library);
    if (styles.isEmpty()) {
        return result;
    }

    // Drawn by Qt under the family it gives the file.
    const QString qtFamily = registerFile(file);
    FcPattern *pattern = FcFreeTypeQuery(reinterpret_cast<const FcChar8 *>(QFile::encodeName(file).constData()), 0, nullptr, nullptr);
    QString sample = QStringLiteral("Aa");
    if (pattern) {
        FcCharSet *charset = nullptr;
        FcPatternGetCharSet(pattern, FC_CHARSET, 0, &charset);
        sample = sampleFor(charset);
        FcPatternDestroy(pattern);
    }
    // Installed already: a font of the same family and first style that fontconfig has.
    bool installed = false;
    const QString firstStyle = styles.constFirst().toMap().value(QStringLiteral("style")).toString();
    for (const QVariant &entry : std::as_const(m_families)) {
        const QVariantMap known = entry.toMap();
        if (known.value(QStringLiteral("family")).toString() != family) {
            continue;
        }
        for (const QVariant &style : known.value(QStringLiteral("styles")).toList()) {
            if (style.toMap().value(QStringLiteral("style")).toString() == firstStyle) {
                installed = true;
            }
        }
    }
    result.insert(QStringLiteral("ok"), true);
    result.insert(QStringLiteral("family"), family);
    result.insert(QStringLiteral("qtFamily"), qtFamily.isEmpty() ? family : qtFamily);
    result.insert(QStringLiteral("styles"), styles);
    result.insert(QStringLiteral("sample"), sample);
    result.insert(QStringLiteral("installed"), installed);
    return result;
}

QVariantList FontLibrary::validate(const QStringList &paths) const
{
    QVariantList results;
    FT_Library library = nullptr;
    FT_Init_FreeType(&library);
    for (const QString &path : paths) {
        const QString file = path.startsWith(QLatin1String("file:")) ? QUrl(path).toLocalFile() : path;
        QStringList problems;
        QStringList warnings;
        QString name = QFileInfo(file).fileName();
        FT_Face face = nullptr;
        if (!QFileInfo(file).isReadable()) {
            problems.append(QStringLiteral("The file can’t be read."));
        } else if (!library || FT_New_Face(library, QFile::encodeName(file).constData(), 0, &face) != 0) {
            problems.append(QStringLiteral("The file isn’t a font, or it is damaged."));
        } else {
            const QString family = QString::fromUtf8(face->family_name ? face->family_name : "");
            if (family.isEmpty()) {
                problems.append(QStringLiteral("The font has no name."));
            } else {
                name = family + QLatin1Char(' ') + QString::fromUtf8(face->style_name ? face->style_name : "");
            }
            if (face->num_glyphs < 2) {
                problems.append(QStringLiteral("The font has no characters."));
            }
            bool unicode = false;
            for (int i = 0; i < face->num_charmaps; ++i) {
                if (face->charmaps[i]->encoding == FT_ENCODING_UNICODE) {
                    unicode = true;
                }
            }
            if (!unicode) {
                warnings.append(QStringLiteral("The font has no Unicode character map; some apps can’t use it."));
            }
            if (!FT_Get_Postscript_Name(face)) {
                warnings.append(QStringLiteral("The font has no PostScript name."));
            }
            if (FT_IS_SFNT(face) && sfntName(face, TT_NAME_ID_VERSION_STRING).isEmpty()) {
                warnings.append(QStringLiteral("The font doesn’t say its version."));
            }
            // A font of the same name installed already.
            for (const QVariant &entry : std::as_const(m_families)) {
                const QVariantMap known = entry.toMap();
                if (known.value(QStringLiteral("family")).toString() != family) {
                    continue;
                }
                for (const QVariant &style : known.value(QStringLiteral("styles")).toList()) {
                    const QVariantMap s = style.toMap();
                    if (s.value(QStringLiteral("style")).toString() == QString::fromUtf8(face->style_name)
                        && QFileInfo(s.value(QStringLiteral("file")).toString()).canonicalFilePath() != QFileInfo(file).canonicalFilePath()) {
                        warnings.append(QStringLiteral("A font with the same name is already installed."));
                        break;
                    }
                }
            }
            FT_Done_Face(face);
        }
        results.append(QVariantMap{
            {QStringLiteral("file"), file},
            {QStringLiteral("name"), name},
            {QStringLiteral("problems"), problems},
            {QStringLiteral("warnings"), warnings},
        });
    }
    if (library) {
        FT_Done_FreeType(library);
    }
    return results;
}

QString FontLibrary::install(const QStringList &paths)
{
    const QString folder = userFontFolder();
    if (!QDir().mkpath(folder)) {
        return QStringLiteral("The folder %1 couldn’t be made.").arg(folder);
    }
    QStringList failed;
    for (const QVariant &checked : validate(paths)) {
        const QVariantMap check = checked.toMap();
        const QString file = check.value(QStringLiteral("file")).toString();
        if (!check.value(QStringLiteral("problems")).toStringList().isEmpty()) {
            failed.append(QFileInfo(file).fileName());
            continue;
        }
        const QString target = folder + QLatin1Char('/') + QFileInfo(file).fileName();
        if (QFileInfo(target).canonicalFilePath() == QFileInfo(file).canonicalFilePath()) {
            continue;
        }
        QFile::remove(target);
        if (!QFile::copy(file, target)) {
            failed.append(QFileInfo(file).fileName());
        }
    }
    runFcCache();
    if (!failed.isEmpty()) {
        return QStringLiteral("These couldn’t be installed: %1.").arg(failed.join(QStringLiteral(", ")));
    }
    return QString();
}

QString FontLibrary::remove(const QStringList &files)
{
    QStringList failed;
    for (const QString &file : files) {
        // Only the user's own; the system's fonts belong to the system.
        if (!isUserFile(file) || !QFile::moveToTrash(file)) {
            failed.append(QFileInfo(file).fileName());
        }
    }
    runFcCache();
    if (!failed.isEmpty()) {
        return QStringLiteral("These couldn’t be removed: %1.").arg(failed.join(QStringLiteral(", ")));
    }
    return QString();
}

void FontLibrary::runFcCache()
{
    m_busy = true;
    Q_EMIT busyChanged();
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process] {
        process->deleteLater();
        // fontconfig reads its configuration and caches again.
        FcInitReinitialize();
        reload();
        m_busy = false;
        Q_EMIT busyChanged();
        Q_EMIT installed();
    });
    process->start(QStringLiteral("fc-cache"), {QStringLiteral("-f"), userFontFolder()});
}

void FontLibrary::showInFiles(const QString &file) const
{
    // The file manager's interface every desktop's has: Files shows the file in its folder.
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"),
                                                          QStringLiteral("/org/freedesktop/FileManager1"),
                                                          QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    message.setArguments({QStringList{QUrl::fromLocalFile(file).toString()}, QString()});
    QDBusConnection::sessionBus().asyncCall(message);
}

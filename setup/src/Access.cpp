#include "Access.h"

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QProcess>
#include <QStandardPaths>

namespace
{
const QString kdeglobals = QStringLiteral("kdeglobals");
const QString kwinrc = QStringLiteral("kwinrc");
const QString kaccessrc = QStringLiteral("kaccessrc");
const QString kcminputrc = QStringLiteral("kcminputrc");
const QString yes = QStringLiteral("true");
const QString no = QStringLiteral("false");

// A feature that is one or more settings, each with what it is when the feature is on and
// when it is off (nothing: the key is taken away, and the system's default applies), and
// what it is when nobody has set it.
struct Setting {
    QString file;
    QString group;
    QString key;
    QString on;
    std::optional<QString> off;
    QString fallback;
};

// Pointer sizes, in pixels: a step up from the usual. The usual is Kubuntu's 30 (its
// kf5-settings, under the system's), KDE's own 24 without it; a pointer of 40 or more
// counts as larger.
const QString largerPointer = QStringLiteral("48");
const int normalPointer = 24;
const int largerFrom = 40;

// KDE's contrast for frames and controls (0 to 10, and 0 to 1 for frames' lines): at the
// top of each scale, which is as near as KDE comes to a high-contrast setting.
const QString fullContrast = QStringLiteral("10");
const QString fullFrameContrast = QStringLiteral("0.6");

// How much larger text is made, in points, and the fonts it is made larger in: every one
// KDE's Fonts settings name, which every program of the desktop's reads.
const int textStep = 2;
const QList<QPair<QString, QString>> fonts{
    {QStringLiteral("General"), QStringLiteral("font")},
    {QStringLiteral("General"), QStringLiteral("menuFont")},
    {QStringLiteral("General"), QStringLiteral("toolBarFont")},
    {QStringLiteral("General"), QStringLiteral("smallestReadableFont")},
    {QStringLiteral("General"), QStringLiteral("fixed")},
    {QStringLiteral("WM"), QStringLiteral("activeFont")},
};
// Where it is noted that text has been made larger, so that a later Setup knows.
const QString ownGroup = QStringLiteral("WaveOS");
const QString largerTextKey = QStringLiteral("LargerText");

QList<Setting> settingsOf(const QString &feature)
{
    if (feature == QLatin1String("screenReader")) {
        return {{kaccessrc, QStringLiteral("ScreenReader"), QStringLiteral("Enabled"), yes, no, no}};
    }
    if (feature == QLatin1String("zoom")) {
        // KWin's zoom effect is on unless it has been turned off.
        return {{kwinrc, QStringLiteral("Plugins"), QStringLiteral("zoomEnabled"), yes, no, yes}};
    }
    if (feature == QLatin1String("shakePointer")) {
        return {{kwinrc, QStringLiteral("Plugins"), QStringLiteral("shakecursorEnabled"), yes, no, yes}};
    }
    if (feature == QLatin1String("stickyKeys")) {
        return {{kaccessrc, QStringLiteral("Keyboard"), QStringLiteral("StickyKeys"), yes, no, no}};
    }
    if (feature == QLatin1String("slowKeys")) {
        return {{kaccessrc, QStringLiteral("Keyboard"), QStringLiteral("SlowKeys"), yes, no, no}};
    }
    if (feature == QLatin1String("bounceKeys")) {
        return {{kaccessrc, QStringLiteral("Keyboard"), QStringLiteral("BounceKeys"), yes, no, no}};
    }
    if (feature == QLatin1String("mouseKeys")) {
        return {{kaccessrc, QStringLiteral("Mouse"), QStringLiteral("MouseKeys"), yes, no, no}};
    }
    if (feature == QLatin1String("flashScreen")) {
        return {{kaccessrc, QStringLiteral("Bell"), QStringLiteral("VisibleBell"), yes, no, no}};
    }
    if (feature == QLatin1String("reduceMotion")) {
        return {{kdeglobals, QStringLiteral("KDE"), QStringLiteral("AnimationDurationFactor"), QStringLiteral("0"), std::nullopt, QStringLiteral("1")}};
    }
    if (feature == QLatin1String("contrast")) {
        return {{kdeglobals, QStringLiteral("KDE"), QStringLiteral("contrast"), fullContrast, std::nullopt, QStringLiteral("7")},
                {kdeglobals, QStringLiteral("KDE"), QStringLiteral("frameContrast"), fullFrameContrast, std::nullopt, QStringLiteral("0.2")}};
    }
    if (feature == QLatin1String("largerPointer")) {
        return {{kcminputrc, QStringLiteral("Mouse"), QStringLiteral("cursorSize"), largerPointer, std::nullopt, QString::number(normalPointer)}};
    }
    return {};
}

QString id(const QString &file, const QString &group, const QString &key)
{
    return file + QLatin1Char('|') + group + QLatin1Char('|') + key;
}

// A font as KDE writes it ("Inter,10,-1,5,..."), its size in points moved by `by`.
QString resized(const QString &font, int by)
{
    QStringList parts = font.split(QLatin1Char(','));
    if (parts.size() < 2) {
        return font;
    }
    bool number = false;
    const double size = parts.at(1).toDouble(&number);
    if (!number || size <= 0) {
        return font;
    }
    parts[1] = QString::number(qMax(1.0, size + by));
    return parts.join(QLatin1Char(','));
}
}

Access::Access(QObject *parent)
    : QObject(parent)
{
    m_largerText = read({kdeglobals, ownGroup, largerTextKey}, no) == yes;
}

int Access::revision() const
{
    return m_revision;
}

QString Access::read(const Place &place, const QString &fallback) const
{
    KSharedConfigPtr config = KSharedConfig::openConfig(place.file);
    config->reparseConfiguration();
    return config->group(place.group).readEntry(place.key, fallback);
}

void Access::write(const Place &place, const QString &value)
{
    KSharedConfigPtr config = KSharedConfig::openConfig(place.file);
    config->reparseConfiguration();
    config->group(place.group).writeEntry(place.key, value, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
}

void Access::remember(const Place &place)
{
    const QString key = id(place.file, place.group, place.key);
    if (m_before.contains(key)) {
        return;
    }
    // The account's own file alone, not the system's defaults under it.
    KConfig own(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + place.file, KConfig::SimpleConfig);
    const KConfigGroup group = own.group(place.group);
    m_before.insert(key, group.hasKey(place.key) ? std::optional<QString>(group.readEntry(place.key, QString())) : std::nullopt);
}

void Access::putBack(const Place &place)
{
    const std::optional<QString> before = m_before.take(id(place.file, place.group, place.key));
    if (before) {
        write(place, *before);
        return;
    }
    KSharedConfigPtr config = KSharedConfig::openConfig(place.file);
    config->reparseConfiguration();
    config->group(place.group).deleteEntry(place.key, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
}

bool Access::isOn(const QString &feature) const
{
    if (feature == QLatin1String("largerText")) {
        return m_largerText;
    }
    if (feature == QLatin1String("largerPointer")) {
        return read({kcminputrc, QStringLiteral("Mouse"), QStringLiteral("cursorSize")}, QString::number(normalPointer)).toInt() >= largerFrom;
    }
    if (feature == QLatin1String("reduceMotion")) {
        return read({kdeglobals, QStringLiteral("KDE"), QStringLiteral("AnimationDurationFactor")}, QStringLiteral("1")).toDouble() == 0;
    }
    const QList<Setting> settings = settingsOf(feature);
    if (settings.isEmpty()) {
        return false;
    }
    const Setting &first = settings.first();
    return read({first.file, first.group, first.key}, first.fallback) == first.on;
}

void Access::setOn(const QString &feature, bool on)
{
    if (on == isOn(feature)) {
        return;
    }
    QStringList files;
    if (feature == QLatin1String("largerText")) {
        // Larger by a step, or back to what each was: the size noted before, or, when
        // Setup made the text larger at another time, a step smaller again.
        for (const auto &[group, key] : fonts) {
            const Place place{kdeglobals, group, key};
            const QString font = read(place);
            if (font.isEmpty()) {
                continue;
            }
            if (on) {
                remember(place);
                write(place, resized(font, textStep));
            } else if (m_before.contains(id(kdeglobals, group, key))) {
                putBack(place);
            } else {
                write(place, resized(font, -textStep));
            }
        }
        if (on) {
            write({kdeglobals, ownGroup, largerTextKey}, yes);
        } else {
            putBack({kdeglobals, ownGroup, largerTextKey});
        }
        m_largerText = on;
        files.append(kdeglobals);
    } else {
        for (const Setting &setting : settingsOf(feature)) {
            const Place place{setting.file, setting.group, setting.key};
            if (on) {
                remember(place);
                write(place, setting.on);
            } else if (m_before.contains(id(setting.file, setting.group, setting.key))) {
                putBack(place);
            } else if (setting.off) {
                write(place, *setting.off);
            } else {
                m_before.insert(id(setting.file, setting.group, setting.key), std::nullopt);
                putBack(place);
            }
            if (!files.contains(setting.file)) {
                files.append(setting.file);
            }
        }
    }
    for (const QString &file : std::as_const(files)) {
        tell(file);
    }
    ++m_revision;
    Q_EMIT changed();
}

void Access::tell(const QString &file)
{
    const auto reconfigureKWin = [] {
        QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"),
                                                                               QStringLiteral("org.kde.KWin"), QStringLiteral("reconfigure")));
    };
    // KDE's programs listen for this to read their colours and settings again: the
    // change's kind (0 the palette, 3 the settings, 5 the pointer) and nothing more. Fonts
    // they read again when kdeglobals says it has changed, which the write itself does.
    const auto notify = [](int kind) {
        QDBusMessage message = QDBusMessage::createSignal(QStringLiteral("/KGlobalSettings"), QStringLiteral("org.kde.KGlobalSettings"), QStringLiteral("notifyChange"));
        message.setArguments({kind, 0});
        QDBusConnection::sessionBus().send(message);
    };
    if (file == kwinrc) {
        reconfigureKWin();
    } else if (file == kaccessrc) {
        // kaccess reads its settings when it starts; started again, it takes the new ones.
        QProcess::startDetached(QStringLiteral("kaccess"), {});
    } else if (file == kdeglobals) {
        notify(0);
        notify(3);
        reconfigureKWin();
    } else if (file == kcminputrc) {
        notify(5);
        reconfigureKWin();
    }
}

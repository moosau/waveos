#include "ThemeIcons.h"

#include <QDir>
#include <QFile>
#include <QIcon>
#include <QSettings>
#include <QStandardPaths>

namespace
{
// The size an icon is drawn at when the interface does not ask for one.
const int defaultSize = 64;

// Where Plasma writes which icon theme the account uses. Without this, a process started
// outside the desktop session (or one that lost XDG_CONFIG_DIRS) falls back to hicolor
// and every symbolic icon comes back empty.
QString configuredTheme()
{
    const QStringList files{
        QDir::homePath() + QStringLiteral("/.config/kdeglobals"),
        QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"),
        QStringLiteral("/etc/xdg/kdeglobals"),
    };
    for (const QString &file : files) {
        if (!QFile::exists(file)) {
            continue;
        }
        QSettings settings(file, QSettings::IniFormat);
        settings.beginGroup(QStringLiteral("Icons"));
        const QString theme = settings.value(QStringLiteral("Theme")).toString();
        settings.endGroup();
        if (!theme.isEmpty()) {
            return theme;
        }
    }
    return QStringLiteral("WaveOS-dark");
}

QString fallbackFor(const QString &theme)
{
    return theme.contains(QStringLiteral("dark"), Qt::CaseInsensitive)
        ? QStringLiteral("breeze-dark")
        : QStringLiteral("breeze");
}

void ensureTheme()
{
    const QString theme = configuredTheme();
    if (QIcon::themeName().isEmpty() || QIcon::themeName() == QLatin1String("hicolor")) {
        QIcon::setThemeName(theme);
    }
    if (QIcon::fallbackThemeName().isEmpty()) {
        QIcon::setFallbackThemeName(fallbackFor(QIcon::themeName().isEmpty() ? theme : QIcon::themeName()));
    }
    // Always keep the system icon directories in the search path.
    QStringList paths = QIcon::themeSearchPaths();
    const QString share = QStringLiteral("/usr/share/icons");
    if (!paths.contains(share)) {
        paths.prepend(share);
        QIcon::setThemeSearchPaths(paths);
    }
}

// Last resort: open a known breeze path so a missing theme entry still draws something.
QPixmap fromBreezeFile(const QString &name, const QSize &wanted)
{
    const QStringList themes{QStringLiteral("breeze-dark"), QStringLiteral("breeze")};
    const QStringList folders{
        QStringLiteral("actions/22"),
        QStringLiteral("actions/24"),
        QStringLiteral("actions/32"),
        QStringLiteral("status/22"),
        QStringLiteral("status/24"),
        QStringLiteral("status/32"),
        QStringLiteral("devices/22"),
        QStringLiteral("places/22"),
        QStringLiteral("preferences/22"),
        QStringLiteral("apps/22"),
        QStringLiteral("categories/22"),
    };
    for (const QString &theme : themes) {
        for (const QString &folder : folders) {
            const QString path = QStringLiteral("/usr/share/icons/%1/%2/%3.svg").arg(theme, folder, name);
            if (!QFile::exists(path)) {
                continue;
            }
            const QPixmap pixmap = QIcon(path).pixmap(wanted);
            if (!pixmap.isNull()) {
                return pixmap;
            }
        }
    }
    return {};
}
}

ThemeIcons::ThemeIcons()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
    ensureTheme();
}

QPixmap ThemeIcons::requestPixmap(const QString &name, QSize *size, const QSize &requestedSize)
{
    ensureTheme();
    const QSize wanted = requestedSize.isValid() ? requestedSize : QSize(defaultSize, defaultSize);
    // An icon is asked for by its name in the icon set, or by the file it is in.
    QPixmap pixmap;
    if (name.startsWith(QLatin1Char('/'))) {
        pixmap = QIcon(name).pixmap(wanted);
    } else {
        pixmap = QIcon::fromTheme(name).pixmap(wanted);
        if (pixmap.isNull()) {
            pixmap = fromBreezeFile(name, wanted);
        }
    }
    // Never hand Qt an empty pixmap: the image provider then fails and the tile shows
    // no sign at all.
    if (pixmap.isNull()) {
        pixmap = QPixmap(wanted);
        pixmap.fill(Qt::transparent);
    }
    if (size) {
        *size = pixmap.size();
    }
    return pixmap;
}

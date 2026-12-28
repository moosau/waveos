#include "ShellPrefs.h"

#include <KConfigGroup>

#include <QFileInfo>
#include <QFile>
#include <QStandardPaths>

namespace
{
// The file KConfig opened: waveosshellrc in the account's config folder.
QString fileOf(const KSharedConfigPtr &config)
{
    const QString name = config->name();
    if (QFileInfo(name).isAbsolute()) {
        return name;
    }
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + name;
}
}

ShellPrefs::ShellPrefs(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("waveosshellrc"), KConfig::NoGlobals))
{
    // Settings writes the file anew each time (a new file put in the old one's place), so
    // the folder is watched as well as the file itself.
    connect(&m_watch, &QFileSystemWatcher::fileChanged, this, &ShellPrefs::reload);
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, this, &ShellPrefs::reload);
    rewatch();
}

int ShellPrefs::revision() const
{
    return m_revision;
}

QVariant ShellPrefs::read(const QString &group, const QString &key, const QVariant &fallback) const
{
    const KConfigGroup values = m_config->group(group);
    if (!values.hasKey(key)) {
        return fallback;
    }
    // As Settings' Prefs: a number from QML arrives as a double.
    if (fallback.typeId() == QMetaType::Double) {
        return values.readEntry(key, fallback.toDouble());
    }
    return values.readEntry(key, fallback);
}

// The file itself, and the folder it is in.
void ShellPrefs::rewatch()
{
    const QString file = fileOf(m_config);
    const QString folder = QFileInfo(file).path();
    if (!m_watch.directories().contains(folder)) {
        m_watch.addPath(folder);
    }
    if (QFile::exists(file) && !m_watch.files().contains(file)) {
        m_watch.addPath(file);
    }
}

// The file changed: read it as it is now, and have every value read again.
void ShellPrefs::reload()
{
    rewatch();
    m_config->reparseConfiguration();
    ++m_revision;
    Q_EMIT changed();
}

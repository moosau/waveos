#include "Dock.h"

#include <KConfigGroup>

#include <QStringList>

Dock::Dock(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("waveosdockrc"), KConfig::NoGlobals))
{
    read();
}

void Dock::read()
{
    const KConfigGroup settings = m_config->group(QStringLiteral("General"));
    m_iconSize = settings.readEntry("iconSize", 50);
    m_magnification = qRound(settings.readEntry("magnification", 31.0));
    m_showIndicators = settings.readEntry("showIndicators", true);
    m_animateLaunch = settings.readEntry("animateLaunch", true);
    m_position = settings.readEntry("position", QStringLiteral("bottom"));
    m_autoHide = settings.readEntry("autoHide", false);
    m_intoIcon = settings.readEntry("minimizeToApplication", false);
    m_showRecents = settings.readEntry("showRecents", true);
}

void Dock::write(const char *key, const QVariant &value)
{
    m_config->group(QStringLiteral("General")).writeEntry(key, value);
    m_config->sync();
    Q_EMIT changed();
}

// The Dock is the shell's, and always there.
bool Dock::present() const
{
    return true;
}

int Dock::iconSize() const
{
    return m_iconSize;
}

void Dock::setIconSize(int size)
{
    size = qBound(16, size, 128);
    if (size != m_iconSize) {
        m_iconSize = size;
        write("iconSize", size);
    }
}

int Dock::magnification() const
{
    return m_magnification;
}

void Dock::setMagnification(int percent)
{
    percent = qBound(0, percent, 100);
    if (percent != m_magnification) {
        m_magnification = percent;
        write("magnification", percent);
    }
}

bool Dock::showIndicators() const
{
    return m_showIndicators;
}

void Dock::setShowIndicators(bool show)
{
    if (show != m_showIndicators) {
        m_showIndicators = show;
        write("showIndicators", show);
    }
}

bool Dock::animateLaunch() const
{
    return m_animateLaunch;
}

void Dock::setAnimateLaunch(bool animate)
{
    if (animate != m_animateLaunch) {
        m_animateLaunch = animate;
        write("animateLaunch", animate);
    }
}

QString Dock::position() const
{
    return m_position;
}

void Dock::setPosition(const QString &edge)
{
    if (edge != m_position && QStringList{QStringLiteral("left"), QStringLiteral("bottom"), QStringLiteral("right")}.contains(edge)) {
        m_position = edge;
        write("position", edge);
    }
}

bool Dock::autoHide() const
{
    return m_autoHide;
}

void Dock::setAutoHide(bool hide)
{
    if (hide != m_autoHide) {
        m_autoHide = hide;
        write("autoHide", hide);
    }
}

bool Dock::intoIcon() const
{
    return m_intoIcon;
}

void Dock::setIntoIcon(bool into)
{
    if (into != m_intoIcon) {
        m_intoIcon = into;
        write("minimizeToApplication", into);
    }
}

bool Dock::showRecents() const
{
    return m_showRecents;
}

void Dock::setShowRecents(bool show)
{
    if (show != m_showRecents) {
        m_showRecents = show;
        write("showRecents", show);
    }
}

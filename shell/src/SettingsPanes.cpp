#include "SettingsPanes.h"

#include <QFile>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace
{
// What people call what a pane sets, where its title does not say it.
const QHash<QString, QStringList> &otherWords()
{
    static const QHash<QString, QStringList> words{
        {QStringLiteral("Search"), {QStringLiteral("search")}},
        {QStringLiteral("Appearance"), {QStringLiteral("dark mode"), QStringLiteral("light mode"), QStringLiteral("accent colour"), QStringLiteral("accent color"), QStringLiteral("theme")}},
        {QStringLiteral("Displays"), {QStringLiteral("brightness"), QStringLiteral("resolution"), QStringLiteral("monitor"), QStringLiteral("screen")}},
        {QStringLiteral("Sound"), {QStringLiteral("volume"), QStringLiteral("speakers"), QStringLiteral("microphone"), QStringLiteral("alert sound"), QStringLiteral("output"), QStringLiteral("input")}},
        {QStringLiteral("Wi-Fi"), {QStringLiteral("wifi"), QStringLiteral("wireless"), QStringLiteral("internet")}},
        {QStringLiteral("Network"), {QStringLiteral("ethernet"), QStringLiteral("proxy"), QStringLiteral("internet")}},
        {QStringLiteral("VPN"), {QStringLiteral("wireguard"), QStringLiteral("openvpn"), QStringLiteral("tunnel")}},
        {QStringLiteral("Users & Groups"), {QStringLiteral("account"), QStringLiteral("user")}},
        {QStringLiteral("Privacy & Security"), {QStringLiteral("privacy"), QStringLiteral("location"), QStringLiteral("camera"), QStringLiteral("permissions"), QStringLiteral("screen recording"), QStringLiteral("encryption")}},
        {QStringLiteral("Screen Time"), {QStringLiteral("usage"), QStringLiteral("app usage"), QStringLiteral("time spent")}},
        {QStringLiteral("Startup Disk"), {QStringLiteral("boot"), QStringLiteral("grub"), QStringLiteral("dual boot"), QStringLiteral("windows")}},
        {QStringLiteral("Transfer or Reset"), {QStringLiteral("reset"), QStringLiteral("factory"), QStringLiteral("defaults")}},
        {QStringLiteral("Login Password"), {QStringLiteral("password"), QStringLiteral("fingerprint")}},
        {QStringLiteral("Lock Screen"), {QStringLiteral("screen saver"), QStringLiteral("password"), QStringLiteral("sleep")}},
        {QStringLiteral("Battery"), {QStringLiteral("power"), QStringLiteral("energy"), QStringLiteral("low power")}},
        {QStringLiteral("Notifications"), {QStringLiteral("alerts"), QStringLiteral("banners")}},
        {QStringLiteral("Focus"), {QStringLiteral("do not disturb"), QStringLiteral("dnd"), QStringLiteral("quiet")}},
        {QStringLiteral("Keyboard Shortcuts"), {QStringLiteral("hotkeys"), QStringLiteral("shortcuts")}},
        {QStringLiteral("Language & Region"), {QStringLiteral("language"), QStringLiteral("region"), QStringLiteral("date format")}},
        {QStringLiteral("Date & Time"), {QStringLiteral("time zone"), QStringLiteral("clock"), QStringLiteral("24-hour")}},
        {QStringLiteral("Desktop & Dock"), {QStringLiteral("dock"), QStringLiteral("hot corners"), QStringLiteral("minimize"), QStringLiteral("tiling"), QStringLiteral("default browser")}},
        {QStringLiteral("Menu Bar"), {QStringLiteral("clock"), QStringLiteral("status"), QStringLiteral("battery percentage")}},
        {QStringLiteral("Storage"), {QStringLiteral("disk"), QStringLiteral("space"), QStringLiteral("free space")}},
        {QStringLiteral("Sharing"), {QStringLiteral("ssh"), QStringLiteral("remote login"), QStringLiteral("hostname"), QStringLiteral("computer name")}},
        {QStringLiteral("Login Items & Extensions"), {QStringLiteral("startup"), QStringLiteral("autostart"), QStringLiteral("login items")}},
        {QStringLiteral("Software Update"), {QStringLiteral("updates"), QStringLiteral("upgrade")}},
        {QStringLiteral("Night Shift"), {QStringLiteral("blue light"), QStringLiteral("warm")}},
        {QStringLiteral("Wallpaper"), {QStringLiteral("background"), QStringLiteral("desktop picture")}},
        {QStringLiteral("Printers & Scanners"), {QStringLiteral("printer"), QStringLiteral("scanner"), QStringLiteral("print")}},
        {QStringLiteral("Mouse"), {QStringLiteral("pointer"), QStringLiteral("scrolling")}},
        {QStringLiteral("Trackpad"), {QStringLiteral("touchpad"), QStringLiteral("gestures"), QStringLiteral("tap to click")}},
        {QStringLiteral("Default Apps"), {QStringLiteral("default apps"), QStringLiteral("open with")}},
        {QStringLiteral("About"), {QStringLiteral("version"), QStringLiteral("serial"), QStringLiteral("memory"), QStringLiteral("storage")}},
    };
    return words;
}

// How well `text` names a pane: 3 its title starts with it, 2 a word of its title or of
// what it is called does, 1 it is somewhere in them; 0 not at all.
int score(const QString &text, const QString &title)
{
    const QString name = title.toLower();
    if (name.startsWith(text)) {
        return 3;
    }
    QStringList words = name.split(QRegularExpression(QStringLiteral("[\\s&-]+")), Qt::SkipEmptyParts);
    const QStringList others = otherWords().value(title);
    for (const QString &other : others) {
        if (other.startsWith(text)) {
            return 2;
        }
    }
    for (const QString &word : std::as_const(words)) {
        if (word.startsWith(text)) {
            return 2;
        }
    }
    // A search of two letters or more inside a longer name ("fi" in Wi-Fi).
    return text.size() >= 3 && (name.contains(text) || others.join(QLatin1Char(' ')).contains(text)) ? 1 : 0;
}
}

SettingsPanes::SettingsPanes(QObject *parent)
    : QObject(parent)
{
}

void SettingsPanes::read()
{
    m_read = true;
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("waveos/settings-panes.json"));
    QFile file(path);
    if (path.isEmpty() || !file.open(QIODevice::ReadOnly)) {
        return;
    }
    m_panes = QJsonDocument::fromJson(file.readAll()).array().toVariantList();
}

QVariantList SettingsPanes::matching(const QString &text)
{
    if (!m_read) {
        read();
    }
    const QString wanted = text.trimmed().toLower();
    if (wanted.size() < 2) {
        return {};
    }
    QList<QPair<int, QVariantMap>> found;
    for (const QVariant &value : std::as_const(m_panes)) {
        const QVariantMap pane = value.toMap();
        const int how = score(wanted, pane.value(QStringLiteral("title")).toString());
        if (how > 0) {
            found.append({how, pane});
        }
    }
    std::stable_sort(found.begin(), found.end(), [](const auto &a, const auto &b) {
        return a.first > b.first;
    });
    QVariantList out;
    for (const auto &pane : std::as_const(found)) {
        out.append(pane.second);
    }
    return out;
}

void SettingsPanes::open(const QString &title) const
{
    QProcess::startDetached(QStringLiteral("waveos-settings"), {QStringLiteral("--pane"), title});
}

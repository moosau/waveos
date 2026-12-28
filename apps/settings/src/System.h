#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

// What the panes ask of the machine. Each setting is read and changed through the tool
// the system already has for it; this is the one place those tools are named, so a pane
// never runs a program itself.
class System : public QObject
{
    Q_OBJECT
    // The name Settings answers to on the session bus; see open().
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Settings")
    Q_PROPERTY(qreal volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY volumeChanged)
    Q_PROPERTY(QString computerName READ computerName CONSTANT)
    Q_PROPERTY(QString systemVersion READ systemVersion CONSTANT)
    Q_PROPERTY(QString processor READ processor CONSTANT)
    Q_PROPERTY(QString memory READ memory CONSTANT)
    Q_PROPERTY(QString kernel READ kernel CONSTANT)

public:
    explicit System(QObject *parent = nullptr);


    qreal volume() const;
    void setVolume(qreal volume);
    bool muted() const;
    void setMuted(bool muted);


    QString computerName() const;
    QString systemVersion() const;
    QString processor() const;
    QString memory() const;
    QString kernel() const;

    // One entry per screen: {name, label, resolution, refresh, scale, x, y, width, height,
    // primary, mirrors}; mirrors names the screen whose picture it shows, if any.
    Q_INVOKABLE QVariantList displays() const;
    // extend, mirror, or separate. output is the screen separate takes, or empty for
    // the first that is not the main one.
    Q_INVOKABLE void setDisplayMode(const QString &mode, const QString &output = QString()) const;
    // The second desktop (screens/): what `waveos-screens status` says, as its keys.
    Q_INVOKABLE QVariantMap secondScreenStatus() const;
    // The keyboards and pointers it could be given: {id, kind, name}, kind being
    // "keyboard", "pointer" or "keyboard+pointer".
    Q_INVOKABLE QVariantList inputDevices() const;
    Q_INVOKABLE void startSecondScreen() const;
    Q_INVOKABLE void stopSecondScreen() const;
    // kind is "keyboard", "pointer" or "pen"; id is one from inputDevices(), or empty for none.
    Q_INVOKABLE void assignSecondScreenDevice(const QString &kind, const QString &id) const;
    // displays(), secondScreenStatus() and, with devices, inputDevices(), all read at
    // once and without waiting: they take a moment, and the Displays pane reads them
    // every few seconds. screensRead() gives them.
    Q_INVOKABLE void readScreens(bool devices);
    // A display's modes, as KScreen has them (kscreen-doctor): its modes, each { id, width,
    // height, refresh }; the current and preferred modes' ids; and its rotation ("normal",
    // "left", "inverted", "right"). Empty when KScreen does not know the display.
    Q_INVOKABLE QVariantMap outputModes(const QString &name) const;
    // Changes a display to one of its modes (by its id), or turns it.
    Q_INVOKABLE void setOutputMode(const QString &name, const QString &mode) const;
    Q_INVOKABLE void setOutputRotation(const QString &name, const QString &rotation) const;
    // How bright an output is, 0 to 1, as KWin dims it (or the display itself, where it can).
    Q_INVOKABLE void setOutputBrightness(const QString &name, qreal brightness) const;
    // The colour profile an output is shown through: an ICC file's path, or empty for the
    // standard one (sRGB).
    Q_INVOKABLE void setOutputColorProfile(const QString &name, const QString &profile) const;
    // The ICC profiles installed, the system's and this account's: [{name, value}], value
    // the file's path.
    Q_INVOKABLE QVariantList colorProfiles() const;
public Q_SLOTS:
    // Asked by a second Settings that was started while this one is open: show that pane
    // (by its title; none keeps the pane that is showing) and come to the front.
    Q_SCRIPTABLE void open(const QString &pane);

Q_SIGNALS:
    void openRequested(const QString &pane);
    void volumeChanged();
    // devices is empty when readScreens() was not asked for them.
    void screensRead(const QVariantList &displays, const QVariantMap &status, const QVariantList &devices, bool withDevices);

private:
    void readVolume();

    bool m_readingScreens = false;

    qreal m_volume = 0;
    bool m_muted = false;
};

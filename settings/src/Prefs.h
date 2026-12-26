#pragma once

#include <QObject>
#include <QStringList>
#include <QVariant>

// The settings files the desktop's own programs read (kcminputrc, kwinrc, kaccessrc,
// plasmanotifyrc, ...), and the nudges that make those programs read them again. A
// value is written with KConfig's notify flag, so a program that watches its file
// (KWin, plasmashell, kaccess) takes it at once.
class Prefs : public QObject
{
    Q_OBJECT
    // Goes up with every write, so QML that reads through read() can depend on it.
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    explicit Prefs(QObject *parent = nullptr);

    int revision() const;

    // `group` may name a group inside a group with '/': "AC/Display".
    Q_INVOKABLE QVariant read(const QString &file, const QString &group, const QString &key, const QVariant &fallback = {}) const;
    Q_INVOKABLE void write(const QString &file, const QString &group, const QString &key, const QVariant &value);
    // Takes the key away, so the default applies again.
    Q_INVOKABLE void reset(const QString &file, const QString &group, const QString &key);
    // The groups inside a group: the apps in plasmanotifyrc's [Applications], say.
    Q_INVOKABLE QStringList groups(const QString &file, const QString &group) const;
    // Whether a date written under that key is still to come.
    Q_INVOKABLE bool isFuture(const QString &file, const QString &group, const QString &key) const;

    // A plain file's text, empty if it cannot be read.
    Q_INVOKABLE QString readFile(const QString &path) const;

    // A signal with no arguments on the session bus.
    Q_INVOKABLE void emitSignal(const QString &path, const QString &interface, const QString &name);
    // A method on the session bus, not waited for.
    Q_INVOKABLE void call(const QString &service, const QString &path, const QString &interface, const QString &method, const QVariantList &arguments = {});
    // The same, with one unsigned number, which a number from QML is not.
    Q_INVOKABLE void callUnsigned(const QString &service, const QString &path, const QString &interface, const QString &method, uint value);
    // KWin reads its settings again: effects switched on or off, Night Shift.
    Q_INVOKABLE void reconfigureWindowManager();
    // A program started on its own, not waited for.
    Q_INVOKABLE void start(const QString &program, const QStringList &arguments = {});

Q_SIGNALS:
    void changed();

private:
    int m_revision = 0;
};

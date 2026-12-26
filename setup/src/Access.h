#pragma once

#include <QHash>
#include <QObject>
#include <QStringList>

#include <optional>

// The accessibility features Setup offers, under Vision, Motor, Hearing and Cognitive.
// Each is a setting the desktop's own programs
// already follow, the same ones Settings > Accessibility changes: KWin's effects and its
// speed of animation, kaccess's keys, bell and screen reader, the pointer's size, and
// KDE's fonts and contrast. Turned on and off again here, a feature puts back exactly what
// was there before, so that looking through Setup changes nothing that is not left on.
class Access : public QObject
{
    Q_OBJECT
    // Goes up with every change, for QML that reads through isOn() to follow.
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    explicit Access(QObject *parent = nullptr);

    int revision() const;

    // The features by name: "screenReader", "zoom", "largerText", "contrast",
    // "largerPointer", "stickyKeys", "slowKeys", "bounceKeys", "mouseKeys",
    // "flashScreen", "reduceMotion", "shakePointer".
    Q_INVOKABLE bool isOn(const QString &feature) const;
    Q_INVOKABLE void setOn(const QString &feature, bool on);

Q_SIGNALS:
    void changed();

private:
    // A setting in a file of the desktop's: the file, its group and its key.
    struct Place {
        QString file;
        QString group;
        QString key;
    };

    QString read(const Place &place, const QString &fallback = QString()) const;
    void write(const Place &place, const QString &value);
    // What the account's own file had there before Setup first changed it (nothing if it
    // had nothing, so that taking the key away again lets the system's default show).
    void remember(const Place &place);
    void putBack(const Place &place);
    // Tells the programs that read these files to read them again.
    void tell(const QString &file);

    QHash<QString, std::optional<QString>> m_before;
    bool m_largerText = false;
    int m_revision = 0;
};

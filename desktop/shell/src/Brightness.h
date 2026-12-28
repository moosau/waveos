#pragma once

#include <QObject>
#include <QString>

// The screen's brightness, for Control Center's Display slider: the first display Plasma's
// power service can set (org.kde.ScreenBrightness), preferring the built-in one. A screen
// that cannot be set (most external monitors, a machine without the service) leaves
// `available` false, and the slider is not shown.
class Brightness : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY changed)
    // 0 to 1.
    Q_PROPERTY(qreal level READ level NOTIFY changed)

public:
    explicit Brightness(QObject *parent = nullptr);

    bool available() const;
    qreal level() const;

    Q_INVOKABLE void setLevel(qreal level);

Q_SIGNALS:
    void changed();

private Q_SLOTS:
    void brightnessChanged(const QString &display, int value, const QString &source, const QString &context);

private:
    void find();

    quint64 m_request = 0;
    QString m_path;
    QString m_display;
    int m_value = 0;
    int m_max = 0;
};

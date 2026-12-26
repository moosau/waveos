#pragma once

#include <QObject>
#include <QString>
#include <QTimer>

// What is playing now, from any app that speaks MPRIS (Firefox, players, …). Used by the
// Control Center's media tile.
class NowPlaying : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY changed)
    // A track is loaded and playing or paused. The Control Center hides its media tile otherwise.
    Q_PROPERTY(bool present READ present NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString artist READ artist NOTIFY changed)
    Q_PROPERTY(bool playing READ playing NOTIFY changed)
    Q_PROPERTY(QString artUrl READ artUrl NOTIFY changed)

public:
    explicit NowPlaying(QObject *parent = nullptr);

    bool available() const;
    bool present() const;
    QString title() const;
    QString artist() const;
    bool playing() const;
    QString artUrl() const;

    Q_INVOKABLE void playPause();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();

Q_SIGNALS:
    void changed();

private:
    void read();
    QString playerService() const;
    void call(const QString &method);

    QTimer m_refresh;
    QString m_service;
    QString m_title;
    QString m_artist;
    QString m_artUrl;
    bool m_playing = false;
    bool m_present = false;
};

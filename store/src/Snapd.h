#pragma once

#include <QByteArray>
#include <QJsonDocument>
#include <QObject>
#include <QString>

#include <functional>

// snapd, the service that installs snaps, asked over its REST interface on
// /run/snapd.socket, as `snap` itself asks it. One request, one connection: written as
// HTTP/1.1 with "Connection: close", the answer read until snapd hangs up. Its answers are
// JSON: {"type": "sync"|"async"|"error", "status-code", "result", "change"}.
//
// What changes the system (install, remove, refresh) carries X-Allow-Interaction, so that
// snapd asks the session's polkit agent for an administrator's password when it needs one,
// as `snap install` in a terminal does through sudo.
class Snapd : public QObject
{
    Q_OBJECT

public:
    // What came back: the HTTP status, and the body as JSON (null if it was not JSON).
    struct Reply {
        int status = 0;
        QJsonDocument json;
        QString error;
    };
    using Handler = std::function<void(const Reply &)>;

    explicit Snapd(QObject *parent = nullptr);
    // Drops the questions still open without a word to whoever asked: they are going too.
    ~Snapd() override;

    // Whether snapd is there to ask at all.
    static bool available();

    void get(const QString &path, Handler done);
    void post(const QString &path, const QByteArray &json, Handler done);

private:
    void request(const QByteArray &method, const QString &path, const QByteArray &body, Handler done);
};

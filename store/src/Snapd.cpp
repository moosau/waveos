#include "Snapd.h"

#include <QFile>
#include <QJsonObject>
#include <QLocalSocket>
#include <QTimer>

#include <memory>

namespace
{
const QString socketPath = QStringLiteral("/run/snapd.socket");
// Long enough for the store's slowest search; an install answers at once with a change
// to follow, so nothing waits on the socket for the install itself.
constexpr int timeoutMs = 60000;

// A body sent in chunks ("Transfer-Encoding: chunked"), put back together.
QByteArray unchunk(const QByteArray &body)
{
    QByteArray out;
    int at = 0;
    while (at < body.size()) {
        const int lineEnd = body.indexOf("\r\n", at);
        if (lineEnd < 0) {
            break;
        }
        bool ok = false;
        const int size = body.mid(at, lineEnd - at).split(';').first().trimmed().toInt(&ok, 16);
        if (!ok || size == 0) {
            break;
        }
        out += body.mid(lineEnd + 2, size);
        at = lineEnd + 2 + size + 2;
    }
    return out;
}
}

Snapd::Snapd(QObject *parent)
    : QObject(parent)
{
}

// A socket taken away while it is connected says it is disconnected, and the answer then
// went to a Store already half gone: closing it while it looked for updates crashed it.
Snapd::~Snapd()
{
    const QList<QLocalSocket *> open = findChildren<QLocalSocket *>(Qt::FindDirectChildrenOnly);
    for (QLocalSocket *socket : open) {
        socket->disconnect();
        delete socket;
    }
}

bool Snapd::available()
{
    return QFile::exists(socketPath);
}

void Snapd::get(const QString &path, Handler done)
{
    request("GET", path, {}, std::move(done));
}

void Snapd::post(const QString &path, const QByteArray &json, Handler done)
{
    request("POST", path, json, std::move(done));
}

void Snapd::request(const QByteArray &method, const QString &path, const QByteArray &body, Handler done)
{
    auto *socket = new QLocalSocket(this);
    auto received = std::make_shared<QByteArray>();
    auto *timer = new QTimer(socket);
    timer->setSingleShot(true);
    // Answered once, whichever comes first: the answer, an error, or the time running out.
    auto finish = [socket, received, done](const QString &error) {
        if (socket->property("answered").toBool()) {
            return;
        }
        socket->setProperty("answered", true);
        Reply reply;
        reply.error = error;
        const int headEnd = received->indexOf("\r\n\r\n");
        if (error.isEmpty() && headEnd > 0) {
            const QByteArray head = received->left(headEnd);
            QByteArray content = received->mid(headEnd + 4);
            const QList<QByteArray> lines = head.split('\n');
            const QList<QByteArray> statusLine = lines.value(0).split(' ');
            reply.status = statusLine.value(1).toInt();
            if (head.toLower().contains("transfer-encoding: chunked")) {
                content = unchunk(content);
            }
            reply.json = QJsonDocument::fromJson(content);
            if (reply.status >= 400) {
                reply.error = reply.json.object().value(QStringLiteral("result")).toObject()
                                  .value(QStringLiteral("message")).toString();
                if (reply.error.isEmpty()) {
                    reply.error = QStringLiteral("snapd answered %1").arg(reply.status);
                }
            }
        } else if (error.isEmpty()) {
            reply.error = QStringLiteral("snapd gave no answer");
        }
        socket->deleteLater();
        done(reply);
    };

    connect(socket, &QLocalSocket::connected, socket, [socket, method, path, body] {
        QByteArray request = method + ' ' + path.toUtf8() + " HTTP/1.1\r\n"
                             "Host: localhost\r\n"
                             "Connection: close\r\n"
                             "User-Agent: waveos-store\r\n"
                             "X-Allow-Interaction: true\r\n";
        if (!body.isEmpty()) {
            request += "Content-Type: application/json\r\n"
                       "Content-Length: " + QByteArray::number(body.size()) + "\r\n";
        }
        request += "\r\n" + body;
        socket->write(request);
    });
    connect(socket, &QLocalSocket::readyRead, socket, [socket, received] {
        *received += socket->readAll();
    });
    connect(socket, &QLocalSocket::disconnected, socket, [socket, received, finish] {
        *received += socket->readAll();
        finish({});
    });
    connect(socket, &QLocalSocket::errorOccurred, socket, [socket, finish](QLocalSocket::LocalSocketError code) {
        // snapd closing its end after the answer is the end of the answer, not an error.
        if (code == QLocalSocket::PeerClosedError) {
            return;
        }
        finish(socket->errorString());
    });
    connect(timer, &QTimer::timeout, socket, [finish] {
        finish(QStringLiteral("snapd took too long to answer"));
    });
    timer->start(timeoutMs);
    socket->connectToServer(socketPath);
}

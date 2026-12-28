#pragma once

#include <QClipboard>
#include <QFile>
#include <QGuiApplication>
#include <QMimeData>
#include <QProcess>
#include <QTimer>

namespace ClipboardWriter {
// The watcher, installed beside the shell (shell/clipboard).
inline QString helper()
{
    const QString beside = QCoreApplication::applicationDirPath() + QStringLiteral("/../libexec/waveos-clipboard");
    return QFile::exists(beside) ? beside : QStringLiteral("/usr/libexec/waveos-clipboard");
}

// Global menu commands can arrive over D-Bus without a Wayland input
// serial. Let the desktop clipboard service own the selection for pastes.
inline void put(QObject *owner, const QByteArray &data, const QString &type = {})
{
    const auto fallback = [data, type] {
        auto *mime = new QMimeData;
        if (type.isEmpty())
            mime->setText(QString::fromUtf8(data));
        else
            mime->setData(type, data);
        QGuiApplication::clipboard()->setMimeData(mime);
    };
    if (!QGuiApplication::platformName().startsWith(QStringLiteral("wayland")) || !QFile::exists(helper())) {
        fallback();
        return;
    }
    auto *writer = new QProcess(owner);
    QStringList args{QStringLiteral("copy")};
    if (!type.isEmpty())
        args.append(type);
    QObject::connect(writer, &QProcess::finished, writer, [writer, fallback](int code, QProcess::ExitStatus status) {
        if (code || status != QProcess::NormalExit)
            fallback();
        writer->deleteLater();
    });
    QObject::connect(writer, &QProcess::errorOccurred, writer, [writer, fallback](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            fallback();
            writer->deleteLater();
        }
    });
    QTimer::singleShot(3000, writer, &QProcess::kill);
    writer->start(helper(), args);
    writer->write(data);
    writer->closeWriteChannel();
}
} // namespace ClipboardWriter

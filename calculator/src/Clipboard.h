#pragma once

#include <QClipboard>
#include <QGuiApplication>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// The system's clipboard, which QML cannot reach by itself: copying the number shown puts
// it here, pasting reads it.
class Clipboard : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QString text READ text WRITE setText NOTIFY textChanged)

public:
    explicit Clipboard(QObject *parent = nullptr)
        : QObject(parent)
    {
        connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, &Clipboard::textChanged);
    }

    QString text() const
    {
        return QGuiApplication::clipboard()->text();
    }

    void setText(const QString &text)
    {
        QGuiApplication::clipboard()->setText(text);
    }

Q_SIGNALS:
    void textChanged();
};

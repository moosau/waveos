#pragma once

#include "ClipboardWriter.h"
#include <QtQml/qqmlregistration.h>

class Clipboard : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    using QObject::QObject;

    Q_INVOKABLE void copy(const QString &report)
    {
        ClipboardWriter::put(this, report.toUtf8());
    }
};

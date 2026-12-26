#pragma once

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// What Search works out from what is typed, as the design reference's does and puts first: a sum
// ("12*7", "2^10", "sqrt(2)", "15% of 80", "(3+4)/2") or a conversion ("5 km in mi",
// "72 f to c", "3 hours in minutes"). Only words that are a sum or a conversion and
// nothing else are answered, so that a search for "x" or "10 things" is left alone.
class Calculator : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit Calculator(QObject *parent = nullptr);

    // {kind: "calculation" or "conversion", expression: "12 × 7", result: "84",
    // text: "12 × 7 = 84"}, or an empty map when `text` is neither.
    Q_INVOKABLE QVariantMap evaluate(const QString &text) const;
};

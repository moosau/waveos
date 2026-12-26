#pragma once

#include <QObject>
#include <QVariantList>
#include <QVariantMap>

// The languages and regions the system can be shown in: the locales that are installed,
// each named in its own language as WaveOS names them, and examples of how a region
// writes dates and numbers.
class Region : public QObject
{
    Q_OBJECT
    // [{name: "en_GB.UTF-8", language: "English", region: "United Kingdom", label}]
    Q_PROPERTY(QVariantList locales READ locales CONSTANT)

public:
    explicit Region(QObject *parent = nullptr);

    QVariantList locales() const;

    // How that locale writes today's date, the time and a number.
    Q_INVOKABLE QVariantMap sample(const QString &locale) const;

private:
    QVariantList m_locales;
};

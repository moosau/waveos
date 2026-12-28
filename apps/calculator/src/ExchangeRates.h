#pragma once

#include <QDateTime>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;

// The day's exchange rates for Convert mode: the units of each currency one US dollar is,
// as the European Central Bank's reference rates quote them (frankfurter.app, which
// publishes them without a key). They are fetched at the app's start when the copy kept
// from the last fetch is of an earlier day, and that copy is kept in the app's data folder
// for the next start. With no copy and no connection, `rates` stays empty, and Convert
// cannot convert currencies.
class ExchangeRates : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QVariantMap rates READ rates NOTIFY ratesChanged)

public:
    explicit ExchangeRates(QObject *parent = nullptr);

    QVariantMap rates() const;

Q_SIGNALS:
    void ratesChanged();

private:
    void load();
    void refresh();
    void store() const;
    void take(const QByteArray &body);

    QVariantMap m_rates;
    QDateTime m_fetched;
    bool m_refreshing = false;
    QNetworkAccessManager *m_network = nullptr;
};

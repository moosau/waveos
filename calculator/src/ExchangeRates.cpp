#include "ExchangeRates.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

#include <cmath>

namespace
{
// The saved rates, beside the app's data. The European Central Bank publishes them once a
// working day, so a copy is good for a day.
const QString fileName = QStringLiteral("exchange-rates.json");

QString path()
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QLatin1Char('/') + fileName;
}
}

ExchangeRates::ExchangeRates(QObject *parent)
    : QObject(parent)
    , m_network(new QNetworkAccessManager(this))
{
    load();
    refresh();

    // The calculator may stay open for days: the rates are looked at again every six hours,
    // and fetched when they are a day old.
    auto *timer = new QTimer(this);
    timer->setInterval(6 * 60 * 60 * 1000);
    connect(timer, &QTimer::timeout, this, &ExchangeRates::refresh);
    timer->start();
}

QVariantMap ExchangeRates::rates() const
{
    return m_rates;
}

void ExchangeRates::load()
{
    QFile file(path());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll());
    if (!document.isObject()) {
        return;
    }
    const QJsonObject saved = document.object();
    const QVariantMap rates = saved.value(QStringLiteral("rates")).toObject().toVariantMap();
    if (rates.size() < 2) {
        return;
    }
    m_rates = rates;
    m_fetched = QDateTime::fromString(saved.value(QStringLiteral("fetched")).toString(), Qt::ISODate);
}

void ExchangeRates::refresh()
{
    // The day's rates are fetched once a day, and one request goes at a time.
    const QDateTime now = QDateTime::currentDateTimeUtc();
    if (m_refreshing || (m_fetched.isValid() && m_fetched.date() == now.date())) {
        return;
    }
    m_refreshing = true;

    QNetworkRequest request(QUrl(QStringLiteral("https://api.frankfurter.app/latest?from=USD")));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setTransferTimeout(15000);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("WaveOS Calculator"));

    QNetworkReply *reply = m_network->get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        m_refreshing = false;
        if (reply->error() == QNetworkReply::NoError
            && reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 200) {
            take(reply->readAll());
        }
        // Rates of an earlier day are still shown, but today's may come with a connection
        // that is not up yet: the fetch is tried again in a few minutes.
        if (m_fetched.isValid() && m_fetched.date() == QDateTime::currentDateTimeUtc().date()) {
            return;
        }
        QTimer::singleShot(5 * 60 * 1000, this, &ExchangeRates::refresh);
    });
}

void ExchangeRates::take(const QByteArray &body)
{
    const QJsonDocument document = QJsonDocument::fromJson(body);
    if (!document.isObject()) {
        return;
    }
    const QJsonObject answer = document.object();
    // The rates are asked for against the dollar, and used against it: another base would
    // need turning round first.
    if (answer.value(QStringLiteral("base")).toString() != QLatin1String("USD")) {
        return;
    }
    const QJsonObject quoted = answer.value(QStringLiteral("rates")).toObject();
    QVariantMap rates;
    rates.insert(QStringLiteral("USD"), 1.0);
    for (auto it = quoted.begin(); it != quoted.end(); ++it) {
        const double value = it.value().toDouble();
        if (value > 0 && std::isfinite(value)) {
            rates.insert(it.key(), value);
        }
    }
    if (rates.size() < 2) {
        return;
    }
    m_rates = rates;
    m_fetched = QDateTime::currentDateTimeUtc();
    store();
    Q_EMIT ratesChanged();
}

void ExchangeRates::store() const
{
    if (!QDir().mkpath(QFileInfo(path()).absolutePath())) {
        return;
    }
    QSaveFile file(path());
    if (!file.open(QIODevice::WriteOnly)) {
        return;
    }
    QJsonObject saved;
    saved.insert(QStringLiteral("fetched"), m_fetched.toString(Qt::ISODate));
    saved.insert(QStringLiteral("rates"), QJsonObject::fromVariantMap(m_rates));
    file.write(QJsonDocument(saved).toJson(QJsonDocument::Compact));
    file.commit();
}

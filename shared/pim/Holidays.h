#pragma once

#include <QDate>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The public holidays of the country the computer is set to, from KDE's holiday tables
// (KF6 Holidays), shown as a calendar of their own, as a subscribed holiday calendar
// is. KF6 Holidays is installed without the files to build against it, so its library is
// loaded when first needed and its few functions called by their C++ names.
class Holidays : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // The region's code (gb_en-gb...), "" for the computer's own.
    Q_PROPERTY(QString region READ region WRITE setRegion NOTIFY regionChanged)
    // What the calendar is called: "<Country> Holidays".
    Q_PROPERTY(QString name READ name NOTIFY regionChanged)
    Q_PROPERTY(bool available READ available NOTIFY regionChanged)

public:
    explicit Holidays(QObject *parent = nullptr);
    ~Holidays() override;

    QString region() const { return m_region; }
    void setRegion(const QString &region);
    QString name() const { return m_name; }
    bool available() const { return m_object != nullptr; }

    // Each: {key, title, start (a date), end (the day after its last), allDay: true}.
    Q_INVOKABLE QVariantList between(const QDate &from, const QDate &to) const;

Q_SIGNALS:
    void regionChanged();

private:
    void open();

    QString m_region;
    QString m_name;
    void *m_object = nullptr;
};

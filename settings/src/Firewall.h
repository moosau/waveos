#pragma once

#include <QObject>

// The firewall (ufw): whether it is on, read from its settings file, which anyone may
// read; turned on and off as an administrator, the system asking for the password.
class Firewall : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool installed READ installed CONSTANT)
    Q_PROPERTY(bool enabled READ enabled NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString problem READ problem NOTIFY changed)

public:
    explicit Firewall(QObject *parent = nullptr);

    bool installed() const;
    bool enabled() const;
    bool busy() const;
    QString problem() const;

    Q_INVOKABLE void setEnabled(bool on);

Q_SIGNALS:
    void changed();

private:
    void read();

    bool m_enabled = false;
    bool m_busy = false;
    QString m_problem;
};

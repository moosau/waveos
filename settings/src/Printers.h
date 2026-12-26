#pragma once

#include <QObject>
#include <QVariantList>


// Printers through CUPS, and scanners through SANE. A printer is added the way WaveOS
// adds a driverless one: found on the network, and set up with no driver to choose
// (IPP Everywhere).
class Printers : public QObject
{
    Q_OBJECT
    // [{name, info, model, location, state, isDefault}]
    Q_PROPERTY(QVariantList printers READ printers NOTIFY changed)
    // [{uri, name}] found on the network and not added yet.
    Q_PROPERTY(QVariantList nearby READ nearby NOTIFY nearbyChanged)
    Q_PROPERTY(bool searching READ searching NOTIFY nearbyChanged)
    // [{device, name}]
    Q_PROPERTY(QVariantList scanners READ scanners NOTIFY scannersChanged)
    // Looking for scanners takes seconds: SANE asks the network too.
    Q_PROPERTY(bool scanning READ scanning NOTIFY scannersChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    // What went wrong the last time, or "".
    Q_PROPERTY(QString problem READ problem NOTIFY changed)
    // The paper new printing is set on: libpaper's for this account (~/.config/papersize),
    // as "a4" or "letter"; setting it gives CUPS the same as this account's default.
    Q_PROPERTY(QString paperSize READ paperSize WRITE setPaperSize NOTIFY paperSizeChanged)

public:
    explicit Printers(QObject *parent = nullptr);

    QVariantList printers() const;
    QVariantList nearby() const;
    bool searching() const;
    QVariantList scanners() const;
    bool scanning() const;
    bool busy() const;
    QString problem() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void search();
    Q_INVOKABLE void findScanners();
    Q_INVOKABLE void add(const QString &uri, const QString &name);
    Q_INVOKABLE void remove(const QString &name);
    Q_INVOKABLE void makeDefault(const QString &name);

    QString paperSize() const;
    void setPaperSize(const QString &size);

Q_SIGNALS:
    void paperSizeChanged();
    void changed();
    void nearbyChanged();
    void scannersChanged();

private:
    void run(const QString &program, const QStringList &arguments, const QString &failure);

    QVariantList m_printers;
    QVariantList m_nearby;
    QVariantList m_scanners;
    bool m_searching = false;
    bool m_scanning = false;
    int m_running = 0;
    QString m_problem;
};

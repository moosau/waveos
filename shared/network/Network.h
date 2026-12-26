#pragma once

#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

// The machine's connection to a network, and the Wi-Fi networks it could join: what the
// menu bar and Settings both show and change. It is read and changed through the
// system's network service by its own tool, which is named in one place, Network.cpp.
// Nothing here waits for that tool; what it says arrives when it has said it.
class Network : public QObject
{
    Q_OBJECT
    // Every kind of connection the machine can make, not only Wi-Fi.
    Q_PROPERTY(bool networkingOn READ networkingOn WRITE setNetworkingOn NOTIFY changed)
    // There is a Wi-Fi device at all.
    Q_PROPERTY(bool wifiPresent READ wifiPresent NOTIFY changed)
    Q_PROPERTY(bool wifiOn READ wifiOn WRITE setWifiOn NOTIFY changed)
    // The Wi-Fi network joined, or nothing.
    Q_PROPERTY(QString wifiName READ wifiName NOTIFY changed)
    // A cable is plugged in and its connection is up.
    Q_PROPERTY(bool wired READ wired NOTIFY changed)
    // The name of the wired connection that is up, as NetworkManager has it.
    Q_PROPERTY(QString wiredName READ wiredName NOTIFY changed)
    // The addresses of the connection that is up, for the details shown with it.
    Q_PROPERTY(QString address READ address NOTIFY changed)
    Q_PROPERTY(QString gateway READ gateway NOTIFY changed)
    // The machine is sharing its connection as a Wi-Fi hotspot.
    Q_PROPERTY(bool hotspotOn READ hotspotOn WRITE setHotspotOn NOTIFY changed)
    Q_PROPERTY(QString hotspotName READ hotspotName NOTIFY changed)
    Q_PROPERTY(QString hotspotPassword READ hotspotPassword NOTIFY changed)
    // The Wi-Fi networks in reach, strongest first after the one joined:
    // {name, strength (0 to 100), secure, known, joined}.
    Q_PROPERTY(QVariantList networks READ networks NOTIFY changed)
    // Networks whose password is kept that are not in reach right now:
    // {name, secure, known, joined, strength}.
    Q_PROPERTY(QVariantList savedAway READ savedAway NOTIFY changed)
    // The network being joined now, or nothing.
    Q_PROPERTY(QString joining READ joining NOTIFY changed)
    // The sign for all of this in the menu bar: the name of a symbolic icon.
    Q_PROPERTY(QString icon READ icon NOTIFY changed)

public:
    explicit Network(QObject *parent = nullptr);

    bool networkingOn() const;
    void setNetworkingOn(bool on);
    bool wifiPresent() const;
    bool wifiOn() const;
    void setWifiOn(bool on);
    QString wifiName() const;
    bool wired() const;
    QString wiredName() const;
    QString address() const;
    QString gateway() const;
    bool hotspotOn() const;
    void setHotspotOn(bool on);
    QString hotspotName() const;
    QString hotspotPassword() const;
    QVariantList networks() const;
    QVariantList savedAway() const;
    QString joining() const;
    QString icon() const;

    // The icon for a network of that strength.
    Q_INVOKABLE static QString strengthIcon(int strength);
    // Looks for networks afresh; the list follows when the device has listened.
    Q_INVOKABLE void search();
    // Joins a network. A password is needed the first time for one that is secure; it
    // is kept, so not after. Ends in joined() or joinFailed().
    Q_INVOKABLE void join(const QString &name, const QString &password = QString());
    // Joins a network that does not show itself in a scan.
    Q_INVOKABLE void joinHidden(const QString &name, const QString &password = QString());
    // Leaves the network joined.
    Q_INVOKABLE void leave();
    // Leaves a network and forgets its password.
    Q_INVOKABLE void forget(const QString &name);

Q_SIGNALS:
    void changed();
    void joined(const QString &name);
    // passwordWanted: asking for the password, again or for the first time, may mend it.
    void joinFailed(const QString &name, bool passwordWanted, const QString &why);

private:
    void read();
    void tell(const QStringList &arguments);
    void endedJoin(const QString &name, bool asKept, bool worked, const QString &said);
    void startJoin(const QString &name, const QStringList &arguments, bool asKept);
    void joinWithPassword(const QString &name, const QString &password, bool hidden);

    QTimer m_refresh;
    bool m_networkingOn = true;
    bool m_wifiPresent = false;
    bool m_wifiOn = false;
    QString m_wifiDevice;
    QString m_wifiName;
    bool m_wired = false;
    QString m_wiredName;
    QString m_address;
    QString m_gateway;
    bool m_hotspotOn = false;
    QString m_hotspotName;
    QString m_hotspotPassword;
    QVariantList m_networks;
    QStringList m_known;
    QString m_joining;
    // How many answers the reading in hand is still waiting for.
    int m_reading = 0;
    bool m_different = false;
};

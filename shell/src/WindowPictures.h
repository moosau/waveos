#pragma once

#include <QHash>
#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QReadWriteLock>

#include <memory>

class Screenshot;

// Pictures of windows put away in the Dock, by the window manager's name for each: taken as
// the window goes, small, and shown as image://window/<name>?<revision>.
class WindowPictures : public QObject
{
    Q_OBJECT
    // Counts up with every picture taken or dropped.
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    WindowPictures(Screenshot *screenshot, QObject *parent = nullptr);

    int revision() const { return m_revision; }
    Q_INVOKABLE void take(const QString &window);
    Q_INVOKABLE void drop(const QString &window);
    // The picture's address, empty when there is none.
    Q_INVOKABLE QString address(const QString &window) const;

    // The engine's, which it deletes; they share the pictures.
    QQuickImageProvider *provider() const;

    struct Store {
        QReadWriteLock lock;
        QHash<QString, QImage> pictures;
    };

Q_SIGNALS:
    void changed();

private:
    Screenshot *m_screenshot;
    std::shared_ptr<Store> m_store;
    int m_revision = 0;
};

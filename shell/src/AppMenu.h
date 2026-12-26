#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The menus of one window, for the menu bar to show. An app publishes its menus on the
// session bus (the "dbusmenu" interface) and the window manager says where; given that
// place, this reads the menus and tells the app which entry was chosen.
class AppMenu : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString service READ service WRITE setService NOTIFY placeChanged)
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY placeChanged)
    // The menus along the bar: [{id, label}].
    Q_PROPERTY(QVariantList titles READ titles NOTIFY titlesChanged)

public:
    explicit AppMenu(QObject *parent = nullptr);

    QString service() const;
    void setService(const QString &service);
    QString path() const;
    void setPath(const QString &path);
    QVariantList titles() const;

    // What is inside the menu or submenu `parent`:
    // [{id, label, enabled, separator, checkable, checked, submenu, shortcut, icon}].
    Q_INVOKABLE QVariantList entries(int parent);
    Q_INVOKABLE void choose(int id);

Q_SIGNALS:
    void placeChanged();
    void titlesChanged();

private Q_SLOTS:
    void layoutUpdated(uint revision, int parent);

private:
    void follow();
    void readTitles();

    QString m_service;
    QString m_path;
    QString m_followedService;
    QString m_followedPath;
    QVariantList m_titles;
};

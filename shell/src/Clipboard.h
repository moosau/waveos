#pragma once

#include <QByteArray>
#include <QObject>
#include <QPointer>
#include <QProcess>
#include <QVariantList>

class FrontWindow;

// What has been copied, newest first, for Search's Clipboard and for its search of
// everything, as the design reference keeps it: text, and pictures, each with the app it was copied
// in. Watched through waveos-clipboard (../clipboard), which reads the clipboard however
// it was set, from any app, by KWin's data control protocol, and writes each picture to a
// file of its own (~/.local/share/waveos/clipboard-pictures). Wayland does not say which
// app a copy came from; the app in front when it came is taken for it. Nothing a password
// manager marks as secret is kept, and the history and its pictures are files only their
// owner can read.
class Clipboard : public QObject
{
    Q_OBJECT
    // Newest first: { text, time (milliseconds since 1970), app (the launcher entry of the
    // app it came from, or empty), and for a picture: picture (its file://), kind ("PNG
    // Image"), width and height }.
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)
    // Whether the clipboard is being watched at all (the watcher is there and running).
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit Clipboard(QObject *parent = nullptr);
    ~Clipboard() override;

    // Where the app in front is to be learnt, to say where each copy came from.
    void setFrontWindow(FrontWindow *front);

    QVariantList items() const;
    bool available() const;

    // The copies whose text has these words in it, newest first; a picture where the words
    // name it ("image", its kind, or its app).
    Q_INVOKABLE QVariantList matching(const QString &text) const;
    // Puts a copy back on the clipboard, and so at the top of the history.
    Q_INVOKABLE void copy(qint64 time);
    // Puts any text on the clipboard (Search's answer to a sum).
    Q_INVOKABLE void copyText(const QString &text);
    // Puts anything of the given type on the clipboard (a screenshot, as image/png).
    void copyData(const QByteArray &data, const QString &type);
    Q_INVOKABLE void remove(qint64 time);
    Q_INVOKABLE void clear();

Q_SIGNALS:
    void changed();
    void availableChanged();

private:
    struct Copy {
        QString text;
        qint64 time = 0;
        QString app;
        // A picture's file, and what it is.
        QString picture;
        QString kind;
        int width = 0;
        int height = 0;
    };

    void watch();
    void arrived();
    void add(const QString &text);
    void addPicture(const QString &path);
    void forget(int index);
    void forgetOld();
    void load();
    void save() const;
    void put(const QByteArray &data, const QString &type);
    QString frontApp() const;
    QVariantMap described(const Copy &copy) const;

    QList<Copy> m_copies;
    QProcess m_watcher;
    QByteArray m_pending;
    bool m_available = false;
    QPointer<FrontWindow> m_front;
};

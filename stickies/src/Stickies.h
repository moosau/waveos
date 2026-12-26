#pragma once

#include <QJsonArray>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

// The notes on the desktop, kept between sessions in ~/.local/share/waveos/waveos-stickies
// (stickies.json): each {id, html, color, x, y, width, height, collapsed, floating,
// translucent, created, modified}. Changes are written a moment after they are made, and
// at once when Stickies quits.
//
// Stickies comes back at login if it was open when the session ended:
// it notes that it is open while it runs (`open`), and Quit notes that it is not.
class Stickies : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList notes READ notes NOTIFY notesChanged)

public:
    explicit Stickies(QObject *parent = nullptr);
    ~Stickies() override;

    QVariantList notes() const;

    // A new note of the colour named, at a place (or, at -1, a little below and right of
    // the last one); gives its id.
    Q_INVOKABLE QString add(const QString &color, int x = -1, int y = -1, const QString &html = QString());
    // Changes some of a note's keys.
    Q_INVOKABLE void update(const QString &id, const QVariantMap &changes);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE QVariantMap note(const QString &id) const;
    // A text file of the note, or a file read into a new note.
    Q_INVOKABLE bool exportText(const QString &id, const QString &url);
    Q_INVOKABLE QString importText(const QString &url);
    // The order Window ▸ Arrange By puts the notes in, by color, content or date: their
    // ids, the first at the top left.
    Q_INVOKABLE QStringList arranged(const QString &by) const;
    // Quit from the menu: Stickies does not come back at the next login.
    Q_INVOKABLE void quit();
    // The session is ending (logging out): windows closed now are not the user quitting,
    // and Stickies comes back at the next login.
    Q_INVOKABLE bool sessionEnding() const;
    void setSessionEnding();

    // Whether Stickies was open when the last session ended.
    static bool wasOpen();

Q_SIGNALS:
    void notesChanged();

private:
    void load();
    void writeNow();
    void setOpen(bool open);
    int indexOf(const QString &id) const;

    QJsonArray m_notes;
    QTimer m_saving;
    bool m_ending = false;
};

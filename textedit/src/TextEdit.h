#pragma once

#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QUrl>
#include <QVariantMap>

class QQmlApplicationEngine;
class QQuickWindow;

// TextEdit itself: its windows (one DocumentWindow.qml a document), and the one TextEdit
// that runs: started again, it hands the files it was given to that one over the session
// bus, which opens each in a window of its own.
class TextEdit : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.TextEdit")

    // The settings of Edit > Spelling and Grammar and Edit > Substitutions, which every
    // window shares and TextEdit remembers (~/.config/waveos/waveos-textedit.conf), with
    // TextEdit's defaults: all on but Smart Links.
    Q_PROPERTY(bool checkSpellingWhileTyping READ checkSpellingWhileTyping WRITE setCheckSpellingWhileTyping NOTIFY preferencesChanged)
    Q_PROPERTY(bool smartQuotes READ smartQuotes WRITE setSmartQuotes NOTIFY preferencesChanged)
    Q_PROPERTY(bool smartDashes READ smartDashes WRITE setSmartDashes NOTIFY preferencesChanged)
    Q_PROPERTY(bool smartLinks READ smartLinks WRITE setSmartLinks NOTIFY preferencesChanged)
    Q_PROPERTY(bool textReplacement READ textReplacement WRITE setTextReplacement NOTIFY preferencesChanged)
    // Text Replacement's list, starting with "omw" for "On my way!".
    Q_PROPERTY(QVariantMap replacements READ replacements NOTIFY preferencesChanged)

public:
    explicit TextEdit(QQmlApplicationEngine *engine, QObject *parent = nullptr);

    // Takes the bus name; false if another TextEdit has it.
    bool claim();
    // Asks the TextEdit that runs to open these; false if there was none to ask.
    static bool handOver(const QStringList &urls);
    // A path or URL typed on the command line, as a URL.
    static QString urlFromArgument(const QString &argument);

    // A window for the file at `url`, or for a new document when it is empty. If the
    // file is open already, its window comes forward instead.
    Q_INVOKABLE void openDocument(const QString &url = QString());
    // The name of the next new document: Untitled, Untitled 2, ...
    Q_INVOKABLE QString nextUntitledName();
    // Where open and save dialogs start.
    Q_INVOKABLE QUrl documentsFolder() const;

    int windowCount() const;

    bool checkSpellingWhileTyping() const { return preference("CheckSpellingWhileTyping", true); }
    void setCheckSpellingWhileTyping(bool on) { setPreference("CheckSpellingWhileTyping", on); }
    bool smartQuotes() const { return preference("SmartQuotes", true); }
    void setSmartQuotes(bool on) { setPreference("SmartQuotes", on); }
    bool smartDashes() const { return preference("SmartDashes", true); }
    void setSmartDashes(bool on) { setPreference("SmartDashes", on); }
    bool smartLinks() const { return preference("SmartLinks", false); }
    void setSmartLinks(bool on) { setPreference("SmartLinks", on); }
    bool textReplacement() const { return preference("TextReplacement", true); }
    void setTextReplacement(bool on) { setPreference("TextReplacement", on); }
    QVariantMap replacements() const;

Q_SIGNALS:
    void preferencesChanged();

public Q_SLOTS:
    // From a second start: open these (a new document if there are none).
    Q_SCRIPTABLE void Open(const QStringList &urls, const QString &activationToken);

private:
    bool preference(const char *key, bool fallback) const;
    void setPreference(const char *key, bool on);
    void activate(QQuickWindow *window);
    void quitWhenDone();

    QQmlApplicationEngine *m_engine;
    QList<QPointer<QQuickWindow>> m_windows;
    int m_untitled = 0;
};

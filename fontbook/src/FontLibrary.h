#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// The fonts on the computer, as Font Book shows them: every family fontconfig knows, with
// its typefaces, read from fontconfig itself (where each file is, its styles, whether it is
// fixed-width, the languages it covers, the characters it has), and what FreeType reads from
// a font file's name table for Info (its version, designer, copyright, licence...). Fonts
// installed by the user live in ~/.local/share/fonts, where Font Book installs them (and
// fc-cache makes them known); those it can remove, to the Trash. The system's own fonts it
// shows but cannot remove.
class FontLibrary : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{family, styles: [{style, fullName, file, index, weight, italic, user}], count, user
    // (every typeface is the user's), anyUser, mono, sample, languages}], by family name.
    Q_PROPERTY(QVariantList families READ families NOTIFY familiesChanged)
    Q_PROPERTY(int typefaceCount READ typefaceCount NOTIFY familiesChanged)
    // The language of the system, as fontconfig names it ("en"), and as people do ("English").
    Q_PROPERTY(QString language READ language CONSTANT)
    Q_PROPERTY(QString languageName READ languageName CONSTANT)
    // Where fonts the user installs go.
    Q_PROPERTY(QString userFontFolder READ userFontFolder CONSTANT)
    // fc-cache is running (after an install or a removal).
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    explicit FontLibrary(QObject *parent = nullptr);

    QVariantList families() const;
    int typefaceCount() const;
    QString language() const;
    QString languageName() const;
    QString userFontFolder() const;
    bool busy() const;

    // What Info shows of a typeface: {fullName, family, style, kind, version, uniqueName,
    // postScriptName, designer, manufacturer, copyright, trademark, license, description,
    // glyphs, languages, location, size, enabled}.
    Q_INVOKABLE QVariantMap info(const QString &file, int index) const;
    // The characters a typeface has, as code points, at most `limit` of them.
    Q_INVOKABLE QVariantList repertoire(const QString &file, int index, int limit) const;
    // A font file opened from outside (a double click in Files): its typefaces as Font
    // Book can draw them (registered with the application, under the family Qt gives
    // them), whether it is installed already, and what validating it found.
    // {ok, family, qtFamily, styles: [{style, qtFamily, fullName}], sample, installed, problems, warnings}
    Q_INVOKABLE QVariantMap openFile(const QString &path);
    // Checks font files as Font Book's Validate Font does: {file, name, problems: [...],
    // warnings: [...]} for each.
    Q_INVOKABLE QVariantList validate(const QStringList &paths) const;
    // Copies font files into the user's font folder and has fontconfig find them; "" when
    // done, otherwise what went wrong. installed() says when fontconfig has them.
    Q_INVOKABLE QString install(const QStringList &paths);
    // Moves the user's font files to the Trash, and has fontconfig forget them.
    Q_INVOKABLE QString remove(const QStringList &files);
    // A font file being shown, so that QML can draw it by its family (the files of fonts
    // installed while Font Book runs, which Qt has not read): the family Qt gives it.
    Q_INVOKABLE QString registerFile(const QString &file);
    // Shows a file in Files.
    Q_INVOKABLE void showInFiles(const QString &file) const;
    Q_INVOKABLE void reload();

Q_SIGNALS:
    void familiesChanged();
    void busyChanged();
    void installed();

private:
    void runFcCache();

    QVariantList m_families;
    int m_typefaces = 0;
    bool m_busy = false;
    QMap<QString, QString> m_registered;
};

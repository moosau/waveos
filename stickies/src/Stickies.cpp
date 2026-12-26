#include "Stickies.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextDocument>
#include <QUrl>

#include <algorithm>

namespace
{
QString folder()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/waveos-stickies");
    QDir().mkpath(dir);
    return dir;
}

QString listPath()
{
    return folder() + QStringLiteral("/stickies.json");
}

QString openPath()
{
    return folder() + QStringLiteral("/open");
}

// The note Stickies shows the first time it is opened: what it is for, and how to use it.
QString welcome()
{
    return QStringLiteral(
        "<p><b>Welcome to Stickies</b></p><p style=\"-qt-paragraph-type:empty;\"><br /></p>"
        "<p>Stickies keeps short notes on your desktop, where you can see them: things to do, "
        "phone numbers, a line you want at hand. Your notes are kept as you type, and are "
        "here again whenever you open Stickies.</p><p style=\"-qt-paragraph-type:empty;\"><br /></p>"
        "<p>• Choose File &gt; New Note for another note, and Color for its color.</p><p style=\"-qt-paragraph-type:empty;\"><br /></p>"
        "<p>• Double-click a note's title bar to fold it up; double-click it again to open it.</p><p style=\"-qt-paragraph-type:empty;\"><br /></p>"
        "<p>• Choose Window &gt; Float on Top to keep a note above your other windows.</p><p style=\"-qt-paragraph-type:empty;\"><br /></p>"
        "<p>• Click the box at the top left of a note to close it.</p>");
}

const QStringList colourOrder{QStringLiteral("yellow"), QStringLiteral("blue"), QStringLiteral("green"),
                              QStringLiteral("pink"), QStringLiteral("purple"), QStringLiteral("gray")};
}

Stickies::Stickies(QObject *parent)
    : QObject(parent)
{
    m_saving.setSingleShot(true);
    m_saving.setInterval(800);
    connect(&m_saving, &QTimer::timeout, this, &Stickies::writeNow);
    load();
    setOpen(true);
}

Stickies::~Stickies()
{
    if (m_saving.isActive()) {
        writeNow();
    }
}

bool Stickies::wasOpen()
{
    return QFile::exists(openPath());
}

void Stickies::setOpen(bool open)
{
    if (open) {
        QFile file(openPath());
        if (file.open(QIODevice::WriteOnly)) {
            file.write("1\n");
        }
    } else {
        QFile::remove(openPath());
    }
}

void Stickies::quit()
{
    writeNow();
    if (!m_ending) {
        setOpen(false);
    }
    QCoreApplication::quit();
}

bool Stickies::sessionEnding() const
{
    return m_ending;
}

void Stickies::setSessionEnding()
{
    m_ending = true;
    writeNow();
}

void Stickies::load()
{
    QFile file(listPath());
    if (file.open(QIODevice::ReadOnly)) {
        m_notes = QJsonDocument::fromJson(file.readAll()).array();
        return;
    }
    // The first time: one note, saying what Stickies is, tall enough for all of it.
    const QString id = add(QStringLiteral("yellow"), 90, 120, welcome());
    update(id, {{QStringLiteral("height"), 330}});
    writeNow();
}

void Stickies::writeNow()
{
    m_saving.stop();
    QSaveFile file(listPath());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(m_notes).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

int Stickies::indexOf(const QString &id) const
{
    for (int i = 0; i < m_notes.size(); ++i) {
        if (m_notes.at(i).toObject().value(QStringLiteral("id")).toString() == id) {
            return i;
        }
    }
    return -1;
}

QVariantList Stickies::notes() const
{
    return m_notes.toVariantList();
}

QVariantMap Stickies::note(const QString &id) const
{
    const int index = indexOf(id);
    return index < 0 ? QVariantMap() : m_notes.at(index).toObject().toVariantMap();
}

QString Stickies::add(const QString &color, int x, int y, const QString &html)
{
    if (x < 0 || y < 0) {
        x = 90;
        y = 120;
        if (!m_notes.isEmpty()) {
            const QJsonObject last = m_notes.last().toObject();
            x = last.value(QStringLiteral("x")).toInt() + 24;
            y = last.value(QStringLiteral("y")).toInt() + 24;
        }
    }
    const QString id = QStringLiteral("%1").arg(QRandomGenerator::global()->generate(), 8, 16, QLatin1Char('0'));
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    // 353 by 260 points.
    m_notes.append(QJsonObject{
        {QStringLiteral("id"), id},
        {QStringLiteral("html"), html},
        {QStringLiteral("color"), colourOrder.contains(color) ? color : QStringLiteral("yellow")},
        {QStringLiteral("x"), x},
        {QStringLiteral("y"), y},
        {QStringLiteral("width"), 353},
        {QStringLiteral("height"), 260},
        {QStringLiteral("collapsed"), false},
        {QStringLiteral("floating"), false},
        {QStringLiteral("translucent"), false},
        {QStringLiteral("created"), now},
        {QStringLiteral("modified"), now},
    });
    m_saving.start();
    Q_EMIT notesChanged();
    return id;
}

void Stickies::update(const QString &id, const QVariantMap &changes)
{
    const int index = indexOf(id);
    if (index < 0) {
        return;
    }
    QJsonObject note = m_notes.at(index).toObject();
    bool changed = false;
    for (auto it = changes.begin(); it != changes.end(); ++it) {
        const QJsonValue value = QJsonValue::fromVariant(it.value());
        if (note.value(it.key()) != value) {
            note.insert(it.key(), value);
            changed = true;
            if (it.key() == QLatin1String("html")) {
                note.insert(QStringLiteral("modified"), QDateTime::currentMSecsSinceEpoch());
            }
        }
    }
    if (changed) {
        m_notes.replace(index, note);
        m_saving.start();
    }
}

void Stickies::remove(const QString &id)
{
    const int index = indexOf(id);
    if (index < 0) {
        return;
    }
    m_notes.removeAt(index);
    writeNow();
    Q_EMIT notesChanged();
}

bool Stickies::exportText(const QString &id, const QString &url)
{
    const QVariantMap item = note(id);
    QTextDocument document;
    document.setHtml(item.value(QStringLiteral("html")).toString());
    QSaveFile file(QUrl(url).isLocalFile() ? QUrl(url).toLocalFile() : url);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(document.toPlainText().toUtf8());
    file.write("\n");
    return file.commit();
}

QString Stickies::importText(const QString &url)
{
    QFile file(QUrl(url).isLocalFile() ? QUrl(url).toLocalFile() : url);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    const QString text = QString::fromUtf8(file.readAll());
    return add(QStringLiteral("yellow"), -1, -1, text.toHtmlEscaped().replace(QLatin1Char('\n'), QStringLiteral("<br>")));
}

QStringList Stickies::arranged(const QString &by) const
{
    QList<QJsonObject> list;
    for (const QJsonValue &each : m_notes) {
        list.append(each.toObject());
    }
    auto textOf = [](const QJsonObject &note) {
        QTextDocument document;
        document.setHtml(note.value(QStringLiteral("html")).toString());
        return document.toPlainText().trimmed();
    };
    if (by == QLatin1String("color")) {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return colourOrder.indexOf(a.value(QStringLiteral("color")).toString()) < colourOrder.indexOf(b.value(QStringLiteral("color")).toString());
        });
    } else if (by == QLatin1String("content")) {
        std::stable_sort(list.begin(), list.end(), [&](const QJsonObject &a, const QJsonObject &b) {
            return QString::localeAwareCompare(textOf(a), textOf(b)) < 0;
        });
    } else {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return a.value(QStringLiteral("modified")).toInteger() > b.value(QStringLiteral("modified")).toInteger();
        });
    }
    QStringList ids;
    for (const QJsonObject &note : std::as_const(list)) {
        ids.append(note.value(QStringLiteral("id")).toString());
    }
    return ids;
}

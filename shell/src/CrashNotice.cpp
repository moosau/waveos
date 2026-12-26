#include "CrashNotice.h"

#include <KService>
#include <KShell>

#include <QFileInfo>
#include <QRegularExpression>
#include <QStandardPaths>

namespace
{
// Programs that run others: one of these crashing says nothing of which app it ran, whatever
// entry starts with it.
bool runsOthers(const QString &program)
{
    static const QRegularExpression names(QStringLiteral(
        "^(python|perl|ruby|node|nodejs|java|php|lua|tclsh|wish|guile|gjs|mono|dotnet|electron|wine|wine64|qml|bash|dash|zsh|fish|sh|busybox"
        "|env|sudo|pkexec|nohup|timeout|systemd-run|dbus-run-session|dbus-launch|flatpak|bwrap|snap|snap-exec|kioclient|kde-open|xdg-open|gio)[\\d.-]*$"));
    return names.match(program).hasMatch();
}

// The program an app's command starts, when that is the app and nothing more: past `env` and
// the variables it is given, and with nothing after it but options and the files to open. A
// word that is neither can be another program, or a script.
QString programOf(const KService::Ptr &service)
{
    QStringList words = KShell::splitArgs(service->exec());
    while (!words.isEmpty() && (words.first().section(QLatin1Char('/'), -1) == QLatin1String("env")
                                || (words.first().contains(QLatin1Char('=')) && !words.first().startsWith(QLatin1Char('/'))))) {
        words.removeFirst();
    }
    if (words.isEmpty()) {
        return {};
    }
    const QString program = words.takeFirst();
    for (const QString &word : std::as_const(words)) {
        if (!word.startsWith(QLatin1Char('-')) && !word.startsWith(QLatin1Char('%'))) {
            return {};
        }
    }
    return runsOthers(program.section(QLatin1Char('/'), -1)) ? QString() : program;
}

// The one app whose program that is, or none when it is not certain: the very file its entry
// starts, or, for a program inside a snap, the command that snap gives. Where several entries
// start it, those the launcher shows decide, and they have to agree on the app's name.
KService::Ptr appOf(const QString &path)
{
    const QFileInfo crashed(path);
    if (runsOthers(crashed.fileName())) {
        return {};
    }
    const QString file = crashed.canonicalFilePath().isEmpty() ? path : crashed.canonicalFilePath();
    if (runsOthers(file.section(QLatin1Char('/'), -1))) {
        return {};
    }
    const QString snap = path.startsWith(QLatin1String("/snap/")) ? path.section(QLatin1Char('/'), 2, 2) : QString();
    KService::List shown;
    KService::List hidden;
    const KService::List all = KService::allServices();
    for (const KService::Ptr &service : all) {
        const QString program = programOf(service);
        if (program.isEmpty()) {
            continue;
        }
        const QString found = program.startsWith(QLatin1Char('/')) ? program : QStandardPaths::findExecutable(program);
        const bool its = snap.isEmpty() ? !found.isEmpty() && QFileInfo(found).canonicalFilePath() == file
                                        : found == QLatin1String("/snap/bin/") + snap;
        if (its) {
            (service->noDisplay() ? hidden : shown).append(service);
        }
    }
    const KService::List &candidates = shown.isEmpty() ? hidden : shown;
    for (const KService::Ptr &service : candidates) {
        if (service->name() != candidates.constFirst()->name()) {
            return {};
        }
    }
    return candidates.isEmpty() ? KService::Ptr() : candidates.constFirst();
}

// The program's path in the reporter's words, whatever language those are in; "" when it cannot
// be told where it ends. A path can have spaces: the longest that is a file is the program's.
// One that is no file any more (an update took it away) is only taken if it is marked off.
QString pathIn(const QString &body)
{
    static const QRegularExpression marked(QStringLiteral("<(\\w+)[^>]*>(/[^<]+)</\\1>"));
    static const QRegularExpression tags(QStringLiteral("<[^>]*>"));
    static const QRegularExpression begins(QStringLiteral("(?:^|[^\\w/])(/\\w)"));
    static const QRegularExpression space(QStringLiteral("\\s"));
    const auto unescaped = [](QString text) {
        return text.replace(QLatin1String("&lt;"), QLatin1String("<")).replace(QLatin1String("&gt;"), QLatin1String(">")).replace(QLatin1String("&amp;"), QLatin1String("&"));
    };
    const QRegularExpressionMatch whole = marked.match(body);
    if (whole.hasMatch()) {
        return unescaped(whole.captured(2)).trimmed();
    }
    const QString plain = unescaped(QString(body).remove(tags));
    const QRegularExpressionMatch start = begins.match(plain);
    if (!start.hasMatch()) {
        return {};
    }
    for (QString path = plain.mid(start.capturedStart(1)); !path.isEmpty(); path.truncate(qMax(0, path.lastIndexOf(space)))) {
        if (QFileInfo(path).isFile()) {
            return path;
        }
    }
    return {};
}
}

std::optional<CrashNotice> CrashNotice::from(const QString &body, const QVariantMap &hints)
{
    if (hints.value(QStringLiteral("x-kde-appname")).toString() != QLatin1String("drkonqi-coredump-launcher")
        || hints.value(QStringLiteral("x-kde-eventId")).toString() != QLatin1String("applicationCrash")) {
        return std::nullopt;
    }
    const QString path = pathIn(body);
    CrashNotice notice;
    // By its file's name when it is no app, or not certain which.
    QString name = path.isEmpty() ? QStringLiteral("A Program") : path.section(QLatin1Char('/'), -1);
    if (const KService::Ptr app = path.isEmpty() ? KService::Ptr() : appOf(path)) {
        name = app->name();
        notice.icon = app->icon();
    }
    notice.title = QStringLiteral("%1 Quit Unexpectedly").arg(name);
    notice.body = QStringLiteral("Choose Details to see what went wrong.");
    return notice;
}

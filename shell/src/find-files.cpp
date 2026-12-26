// waveos-find-files: the files whose names, or contents, match some words, a path a line, for
// Search (Files.cpp). From KDE's file index (Baloo), or, where that finds nothing (it is off, or
// not done yet), from plocate's list of what is under the home folder.
//
// The words come on its standard input, and that is why it is there: a program's arguments can
// be read by every account of the computer, and baloosearch6 and plocate take words in no other
// way. It asks Baloo's library itself, and has plocate list every file and looks for itself.
// A program of its own, so that Search can stop it as soon as another letter is typed.
//
//   first line    "names" for names alone, or "contents" for contents as well
//   second line   the words
#include <Baloo/Query>

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QRegularExpression>

#include <cstdio>

namespace
{
const int mostFromIndex = 200;
const int mostFromList = 400;
// Letters before the list of every file is read: one or two are in the names of far too many to
// be of use, and it would be read again at each pause in the typing. Words of other scripts can
// be that short.
const int leastForList = 3;

void say(const QString &path)
{
    const QByteArray line = QFile::encodeName(path) + '\n';
    std::fwrite(line.constData(), 1, size_t(line.size()), stdout);
}

int fromIndex(const QString &words, bool contents, const QString &home)
{
    Baloo::Query query;
    query.setSearchString(contents ? words : QStringLiteral("filename:") + words);
    query.setIncludeFolder(QDir(home).canonicalPath());
    query.setLimit(mostFromIndex);
    int found = 0;
    Baloo::ResultIterator results = query.exec();
    while (results.next()) {
        say(results.filePath());
        ++found;
    }
    return found;
}

// As `plocate -i -b` finds them: the words anywhere in a file's name, in capitals or not, or as
// a pattern where they have one of its signs. Hidden files, and all in hidden folders, are left out.
void fromList(const QString &words, const QString &home)
{
    static const QRegularExpression plain(QStringLiteral("^[\\x20-\\x7e]*$"));
    if (words.size() < leastForList && plain.match(words).hasMatch()) {
        return;
    }
    const bool pattern = words.contains(QRegularExpression(QStringLiteral("[*?\\[]")));
    const QRegularExpression wanted(pattern ? QRegularExpression::wildcardToRegularExpression(words, QRegularExpression::NonPathWildcardConversion)
                                            : QRegularExpression::escape(words),
                                    QRegularExpression::CaseInsensitiveOption);
    QProcess list;
    list.setStandardErrorFile(QProcess::nullDevice());
    list.start(QStringLiteral("plocate"), {QStringLiteral("-0"), home + QLatin1Char('/')});
    if (!list.waitForStarted()) {
        return;
    }
    QByteArray rest;
    int found = 0;
    while (found < mostFromList && (list.bytesAvailable() > 0 || list.waitForReadyRead(-1))) {
        rest += list.readAll();
        qsizetype from = 0;
        for (qsizetype end = rest.indexOf('\0'); end >= 0 && found < mostFromList; from = end + 1, end = rest.indexOf('\0', from)) {
            const QString path = QFile::decodeName(rest.mid(from, end - from));
            if (path.startsWith(home + QLatin1Char('/')) && !QStringView(path).mid(home.size()).contains(QLatin1String("/."))
                && wanted.match(path.section(QLatin1Char('/'), -1)).hasMatch()) {
                say(path);
                ++found;
            }
        }
        rest.remove(0, from);
    }
    list.kill();
    list.waitForFinished(1000);
}
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QFile input;
    if (!input.open(stdin, QIODevice::ReadOnly)) {
        return 1;
    }
    const QString what = QString::fromUtf8(input.readLine()).trimmed();
    const QString words = QString::fromUtf8(input.readLine()).trimmed();
    if (words.isEmpty()) {
        return 0;
    }
    if (fromIndex(words, what == QLatin1String("contents"), QDir::homePath()) == 0) {
        fromList(words, QDir::homePath());
    }
    return 0;
}

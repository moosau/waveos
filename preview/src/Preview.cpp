#include "Preview.h"
#include "Annotations.h"

#include <pwd.h>
#include <unistd.h>

#include <KIO/ApplicationLauncherJob>
#include <KIO/JobUiDelegateFactory>
#include <KIO/OpenFileManagerWindowJob>
#include <KWindowSystem>

#include <QClipboard>
#include <QCollator>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QColorSpace>
#include <QImage>
#include <QImageReader>
#include <QLocale>
#include <QMimeData>
#include <QMimeDatabase>
#include <QPainter>
#include <QPdfDocument>
#include <QPdfSelection>
#include <QPrintDialog>
#include <QPrinter>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTimer>

namespace
{
const QString busName = QStringLiteral("org.waveos.Preview");
const QString busPath = QStringLiteral("/Preview");

// A size as Files writes it: 1,000 bytes to the kilobyte.
QString sizeInWords(qint64 bytes)
{
    if (bytes < 1000) {
        return bytes == 1 ? QStringLiteral("1 byte") : QStringLiteral("%1 bytes").arg(bytes);
    }
    const char *units[] = {"KB", "MB", "GB", "TB"};
    double value = bytes;
    int unit = -1;
    while (value >= 1000 && unit < 3) {
        value /= 1000;
        ++unit;
    }
    return QStringLiteral("%1 %2").arg(QLocale().toString(value, 'f', value < 10 ? 1 : 0), QLatin1String(units[unit]));
}
}

Preview::Preview(QQmlApplicationEngine *engine, QObject *parent)
    : QObject(parent)
    , m_engine(engine)
{
}

bool Preview::claim()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return true;
    }
    if (!bus.registerService(busName)) {
        return false;
    }
    bus.registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);
    return true;
}

bool Preview::handOver(const QStringList &urls)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()->isServiceRegistered(busName)) {
        return false;
    }
    QDBusMessage request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Open"));
    request.setArguments({urls, qEnvironmentVariable("XDG_ACTIVATION_TOKEN")});
    const QDBusMessage reply = bus.call(request, QDBus::Block, 5000);
    return reply.type() == QDBusMessage::ReplyMessage;
}

QString Preview::urlFromArgument(const QString &argument)
{
    if (argument.isEmpty()) {
        return {};
    }
    const QUrl asUrl(argument);
    if (asUrl.isValid() && asUrl.scheme() == QLatin1String("file")) {
        return asUrl.toString();
    }
    QString path = argument;
    if (path == QLatin1String("~") || path.startsWith(QLatin1String("~/"))) {
        path.replace(0, 1, QDir::homePath());
    }
    return QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()).toString();
}

QUrl Preview::picturesFolder() const
{
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::PicturesLocation));
}

int Preview::windowCount() const
{
    int count = 0;
    for (const auto &window : m_windows) {
        count += window ? 1 : 0;
    }
    return count;
}

bool Preview::isPdf(const QUrl &url) const
{
    const QMimeType type = QMimeDatabase().mimeTypeForFile(url.toLocalFile());
    return type.inherits(QStringLiteral("application/pdf"));
}

QVariantMap Preview::fileFacts(const QUrl &url) const
{
    const QFileInfo info(url.toLocalFile());
    const QMimeType type = QMimeDatabase().mimeTypeForFile(info);
    const QLocale locale;
    const auto when = [&locale](const QDateTime &time) {
        return time.isValid() ? locale.toString(time, QStringLiteral("d MMMM yyyy 'at' HH:mm")) : QString();
    };
    QVariantMap facts{
        {QStringLiteral("name"), info.fileName()},
        {QStringLiteral("kind"), type.comment()},
        {QStringLiteral("size"), sizeInWords(info.size())},
        {QStringLiteral("bytes"), info.size()},
        {QStringLiteral("where"), QDir::toNativeSeparators(info.absolutePath()).replace(QDir::homePath(), QStringLiteral("~"))},
        {QStringLiteral("created"), when(info.birthTime())},
        {QStringLiteral("modified"), when(info.lastModified())},
    };
    if (!isPdf(url)) {
        const QImageReader reader(info.absoluteFilePath());
        const QSize size = reader.size();
        if (size.isValid()) {
            facts.insert(QStringLiteral("dimensions"), QStringLiteral("%1 × %2").arg(size.width()).arg(size.height()));
        }
    }
    return facts;
}

QSize Preview::pictureSize(const QUrl &url) const
{
    if (!url.isLocalFile() || isPdf(url)) {
        return {};
    }
    QImageReader reader(url.toLocalFile());
    reader.setAutoTransform(true);
    QSize size = reader.size();
    // A photograph taken on its side is shown upright, its sides the other way round.
    if (size.isValid() && reader.transformation().testFlag(QImageIOHandler::TransformationRotate90)) {
        size.transpose();
    }
    return size;
}
QVariantMap Preview::pictureDetails(const QUrl &url) const
{
    if (!url.isLocalFile() || isPdf(url)) {
        return {};
    }
    QImageReader reader(url.toLocalFile());
    const QString format = QString::fromLatin1(reader.format()).toUpper();
    const QImage picture = reader.read();
    if (picture.isNull()) {
        return {};
    }
    QVariantMap details{
        {QStringLiteral("format"), format},
        {QStringLiteral("depth"), QStringLiteral("%1 bits").arg(picture.depth())},
        {QStringLiteral("alpha"), picture.hasAlphaChannel() ? QStringLiteral("Yes") : QStringLiteral("No")},
    };
    if (picture.colorSpace().isValid()) {
        details.insert(QStringLiteral("colourSpace"), picture.colorSpace().description());
    }
    // Dots per metre, as a picture keeps them, in dots per inch.
    if (picture.dotsPerMeterX() > 0) {
        details.insert(QStringLiteral("dpi"), QString::number(qRound(picture.dotsPerMeterX() * 0.0254)));
    }
    return details;
}
QStringList Preview::siblingImages(const QUrl &url) const
{
    const QFileInfo info(url.toLocalFile());
    QStringList filters;
    for (const QByteArray &format : QImageReader::supportedImageFormats()) {
        filters.append(QStringLiteral("*.") + QString::fromLatin1(format));
    }
    QFileInfoList entries = info.dir().entryInfoList(filters, QDir::Files | QDir::Readable);
    QCollator collator;
    collator.setNumericMode(true);
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(entries.begin(), entries.end(), [&collator](const QFileInfo &a, const QFileInfo &b) {
        return collator.compare(a.fileName(), b.fileName()) < 0;
    });
    QStringList urls;
    for (const QFileInfo &entry : std::as_const(entries)) {
        urls.append(QUrl::fromLocalFile(entry.absoluteFilePath()).toString());
    }
    return urls;
}

void Preview::copyFile(const QUrl &url) const
{
    auto *data = new QMimeData;
    data->setUrls({url});
    data->setText(url.toLocalFile());
    QGuiApplication::clipboard()->setMimeData(data);
}

void Preview::showInFiles(const QUrl &url) const
{
    KIO::highlightInFileManager({url});
}

void Preview::openWithOther(const QUrl &url) const
{
    // With no app, the job asks which, with the system's Open With dialog.
    auto *job = new KIO::ApplicationLauncherJob();
    job->setUrls({url});
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

void Preview::print(const QUrl &url) const
{
    QPrinter printer(QPrinter::HighResolution);
    const QString path = url.toLocalFile();
    const bool pdf = isPdf(url);
    QPdfDocument document;
    if (pdf && document.load(path) != QPdfDocument::Error::None) {
        return;
    }
    QPrintDialog dialog(&printer);
    dialog.setWindowTitle(QStringLiteral("Print “%1”").arg(QFileInfo(path).fileName()));
    if (pdf) {
        dialog.setMinMax(1, document.pageCount());
    }
    if (dialog.exec() != QDialog::Accepted) {
        return;
    }
    QPainter painter;
    if (!painter.begin(&printer)) {
        return;
    }
    const QRect area = painter.viewport();
    // A page (or the picture), scaled to fit the paper, in its middle.
    const auto place = [&area](QSizeF size) {
        size.scale(area.size(), Qt::KeepAspectRatio);
        return QRectF(area.x() + (area.width() - size.width()) / 2, area.y() + (area.height() - size.height()) / 2,
                      size.width(), size.height());
    };
    if (pdf) {
        int first = 0;
        int last = document.pageCount() - 1;
        if (printer.printRange() == QPrinter::PageRange) {
            first = qMax(0, printer.fromPage() - 1);
            last = qMin(last, printer.toPage() - 1);
        }
        for (int page = first; page <= last; ++page) {
            const QRectF target = place(document.pagePointSize(page));
            const QImage image = document.render(page, target.size().toSize());
            painter.drawImage(target, image);
            if (page < last) {
                printer.newPage();
            }
        }
    } else {
        const QImage image(path);
        painter.drawImage(place(image.size()), image);
    }
    painter.end();
}

QVariantList Preview::readAnnotations(const QUrl &url) const
{
    if (!url.isLocalFile() || !isPdf(url)) {
        return {};
    }
    return Markup::read(url.toLocalFile());
}

QString Preview::saveAnnotations(const QUrl &source, const QVariantList &annotations, const QUrl &target) const
{
    QString error;
    if (!Markup::write(source.toLocalFile(), annotations, target.toLocalFile(), &error)) {
        return error.isEmpty() ? QStringLiteral("The PDF couldn’t be written.") : error;
    }
    return {};
}

qreal Preview::textBoxHeight(const QString &text, qreal size, qreal width) const
{
    return Markup::textHeight(text, size, width);
}

QString Preview::userName() const
{
    if (const passwd *entry = getpwuid(getuid())) {
        const QString gecos = QString::fromLocal8Bit(entry->pw_gecos).section(QLatin1Char(','), 0, 0).trimmed();
        return gecos.isEmpty() ? QString::fromLocal8Bit(entry->pw_name) : gecos;
    }
    return qEnvironmentVariable("USER");
}

void Preview::copyPageArea(const QUrl &url, int page, const QRectF &area) const
{
    QPdfDocument document;
    if (document.load(url.toLocalFile()) != QPdfDocument::Error::None || area.isEmpty()) {
        return;
    }
    // At twice the page's size, as a screen of twice the pixels would show it.
    const qreal scale = 2;
    const QSizeF points = document.pagePointSize(page);
    const QImage whole = document.render(page, (points * scale).toSize());
    QImage part(whole.size(), QImage::Format_RGB32);
    part.fill(Qt::white);
    QPainter painter(&part);
    painter.drawImage(0, 0, whole);
    painter.end();
    QGuiApplication::clipboard()->setImage(part.copy(QRectF(area.topLeft() * scale, area.size() * scale).toRect()));
}

QVariantMap Preview::textBetween(const QUrl &url, int page, const QPointF &from, const QPointF &to)
{
    const QString path = url.toLocalFile();
    if (path != m_textPath || !m_textDocument) {
        delete m_textDocument;
        m_textDocument = new QPdfDocument(this);
        m_textPath = path;
        if (m_textDocument->load(path) != QPdfDocument::Error::None) {
            delete m_textDocument;
            m_textDocument = nullptr;
            return {};
        }
    }
    const QPdfSelection selection = m_textDocument->getSelection(page, from, to);
    QVariantList quads;
    for (const QPolygonF &line : selection.bounds()) {
        const QRectF box = line.boundingRect();
        quads << box.x() << box.y() << box.width() << box.height();
    }
    return {{QStringLiteral("text"), selection.text()}, {QStringLiteral("quads"), quads}};
}

void Preview::copyText(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}

void Preview::openDocument(const QString &url)
{
    if (url.isEmpty()) {
        return;
    }
    // A file that is open already: its window.
    const QUrl wanted(url);
    for (const auto &window : std::as_const(m_windows)) {
        if (window && window->property("fileUrl").toUrl() == wanted) {
            activate(window);
            return;
        }
    }
    QQmlComponent component(m_engine, QStringLiteral("WaveOSPreview"), QStringLiteral("PreviewWindow"));
    QObject *made = component.createWithInitialProperties({{QStringLiteral("startUrl"), url}});
    auto *window = qobject_cast<QQuickWindow *>(made);
    if (!window) {
        qWarning() << component.errors();
        delete made;
        return;
    }
    m_windows.append(window);
    connect(window, &QWindow::visibleChanged, window, [window](bool visible) {
        if (!visible) {
            window->deleteLater();
        }
    }, Qt::QueuedConnection);
    connect(window, &QObject::destroyed, this, &Preview::quitWhenDone, Qt::QueuedConnection);
}

void Preview::quitWhenDone()
{
    if (windowCount() == 0) {
        QCoreApplication::quit();
    }
}

void Preview::activate(QQuickWindow *window)
{
    if (!window) {
        return;
    }
    window->show();
    window->raise();
    KWindowSystem::activateWindow(window);
}

void Preview::Open(const QStringList &urls, const QString &activationToken)
{
    if (!activationToken.isEmpty()) {
        KWindowSystem::setCurrentXdgActivationToken(activationToken);
    }
    if (urls.isEmpty()) {
        Q_EMIT openRequested();
        return;
    }
    const int before = m_windows.size();
    for (const QString &url : urls) {
        openDocument(url);
    }
    for (int i = before; i < m_windows.size(); ++i) {
        QPointer<QQuickWindow> window = m_windows.at(i);
        QTimer::singleShot(0, this, [this, window] {
            activate(window);
        });
    }
}

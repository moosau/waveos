#include "Annotations.h"
#include <QtTest>

// A form field appears in both the page's annotation list and the catalog.
// The editor must preserve those references when it replaces its own ink.
static QByteArray form()
{
    const QList<QByteArray> objects{
        "<< /Type /Catalog /Pages 2 0 R /AcroForm << /Fields [4 0 R] >> >>",
        "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 400] /Resources << >> /Annots [4 0 R 5 0 R] >>",
        "<< /Type /Annot /Subtype /Widget /FT /Tx /Rect [20 10 110 30] /T (Customer) /V (Alpine) /P 3 0 R >>",
        "<< /Type /Annot /Subtype /Link /Rect [20 45 145 65] /A << /S /URI /URI (https://example.invalid/) >> >>"
    };
    QByteArray pdf = "%PDF-1.7\n";
    QByteArray xref = "xref\n0 6\n0000000000 65535 f \n";
    int id = 0;
    for (const auto &object : objects) {
        xref += QByteArray::number(pdf.size()).rightJustified(10, '0') + " 00000 n \n";
        pdf += QByteArray::number(++id) + " 0 obj\n" + object + "\nendobj\n";
    }
    const auto offset = pdf.size();
    return pdf + xref + "trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n"
         + QByteArray::number(offset) + "\n%%EOF\n";
}

class AnnotationTest : public QObject
{
    Q_OBJECT
private slots:
    void preserveFormAndInk()
    {
        QVERIFY(Markup::canWrite());
        QTemporaryDir dir;
        const auto path = dir.filePath("form.pdf");
        QFile pdf(path);
        QVERIFY(pdf.open(QIODevice::WriteOnly));
        QCOMPARE(pdf.write(form()), form().size());
        pdf.close();
        QVariantMap ink{{"kind", "ink"}, {"page", 0}, {"id", "pen"}, {"x", 40}, {"y", 50},
                        {"w", 90}, {"h", 45}, {"width", 3}, {"color", "#ff0000"},
                        {"strokes", QVariantList{QVariant(QVariantList{0., 0., .5, 1., 1., 0.})}}};
        QString error;
        QVERIFY2(Markup::write(path, {ink}, path, &error), qPrintable(error));
        const auto list = Markup::read(path);
        QCOMPARE(list.size(), 1);
        const auto saved = list.first().toMap();
        QCOMPARE(saved.value("kind").toString(), "ink");
        QCOMPARE(saved.value("strokes").toList().first().toList().size(), 6);
        QVERIFY2(Markup::write(path, list, path, &error), qPrintable(error));
        QCOMPARE(Markup::read(path).size(), 1);
        QVERIFY(pdf.open(QIODevice::ReadOnly));
        const QByteArray bytes = pdf.readAll();
        QVERIFY(bytes.contains("/Widget") && bytes.contains("Alpine") && bytes.contains("/AcroForm"));
        QVERIFY(bytes.contains("/Link") && bytes.contains("example.invalid"));
        if (!QStandardPaths::findExecutable("pdftoppm").isEmpty()) {
            const auto prefix = dir.filePath("check");
            QCOMPARE(QProcess::execute("pdftoppm", {"-singlefile", "-r", "72", "-png", path, prefix}), 0);
            const QImage image(prefix + ".png");
            QCOMPARE(image.size(), QSize(300, 400));
            const QColor point = image.pixelColor(85, 94);
            QVERIFY(point.red() > 180 && point.green() < 100);
        }
    }
};
QTEST_MAIN(AnnotationTest)
#include "annotations.moc"

#include "PimContacts.h"
#include "ContentLines.h"
#include "Eds.h"

#include <QBuffer>
#include <QColor>
#include <QDate>
#include <QFile>
#include <QImage>
#include <QImageReader>
#include <QMimeDatabase>
#include <QUrl>
#include <QUuid>

using ContentLines::Component;
using ContentLines::Property;

namespace
{
void viewChanged(gpointer, gpointer, gpointer self)
{
    static_cast<QTimer *>(self)->start();
}

// Every contact: EDS's word for "anything".
const char *everything = "(contains \"x-evolution-any-field\" \"\")";

// The label a phone number, address or e-mail address has, from its vCard types
// (or the card's own label, item1.X-ABLabel, where it has one).
QString labelOf(const Property &property, const Component &card)
{
    if (!property.group.isEmpty()) {
        for (const Property &each : card.properties) {
            if (each.group == property.group && each.name == QLatin1String("X-ABLABEL")) {
                QString label = each.value;
                // Standard labels are written _$!<Mobile>!$_.
                if (label.startsWith(QLatin1String("_$!<")) && label.endsWith(QLatin1String(">!$_"))) {
                    label = label.mid(4, label.size() - 8);
                }
                return label.toLower();
            }
        }
    }
    const QStringList types = property.paramValues(QStringLiteral("TYPE"));
    const bool fax = types.contains(QLatin1String("FAX"));
    if (types.contains(QLatin1String("CELL"))) {
        return QStringLiteral("mobile");
    }
    if (types.contains(QLatin1String("PAGER"))) {
        return QStringLiteral("pager");
    }
    if (types.contains(QLatin1String("MAIN"))) {
        return QStringLiteral("main");
    }
    if (types.contains(QLatin1String("HOME"))) {
        return fax ? QStringLiteral("home fax") : QStringLiteral("home");
    }
    if (types.contains(QLatin1String("WORK"))) {
        return fax ? QStringLiteral("work fax") : QStringLiteral("work");
    }
    if (fax) {
        return QStringLiteral("fax");
    }
    if (property.name == QLatin1String("URL")) {
        return QStringLiteral("homepage");
    }
    return QStringLiteral("other");
}

// The vCard types for a standard label; one of the user's own goes in X-ABLabel.
QString typesFor(const QString &label, const QString &kind)
{
    const QString lower = label.toLower();
    if (kind == QLatin1String("TEL")) {
        if (lower == QLatin1String("mobile")) {
            return QStringLiteral("CELL");
        }
        if (lower == QLatin1String("home fax")) {
            return QStringLiteral("HOME,FAX");
        }
        if (lower == QLatin1String("work fax")) {
            return QStringLiteral("WORK,FAX");
        }
        if (lower == QLatin1String("pager")) {
            return QStringLiteral("PAGER");
        }
        if (lower == QLatin1String("main")) {
            return QStringLiteral("MAIN,VOICE");
        }
        if (lower == QLatin1String("home") || lower == QLatin1String("work")) {
            return lower.toUpper() + QStringLiteral(",VOICE");
        }
        return QStringLiteral("VOICE");
    }
    if (kind == QLatin1String("EMAIL")) {
        if (lower == QLatin1String("home") || lower == QLatin1String("work")) {
            return lower.toUpper() + QStringLiteral(",INTERNET");
        }
        return QStringLiteral("INTERNET");
    }
    if (lower == QLatin1String("home") || lower == QLatin1String("work")) {
        return lower.toUpper();
    }
    return kind == QLatin1String("ADR") ? QStringLiteral("OTHER") : QString();
}

bool standardLabel(const QString &label, const QString &kind)
{
    static const QStringList phones = {QStringLiteral("mobile"), QStringLiteral("home"),
                                       QStringLiteral("work"), QStringLiteral("main"), QStringLiteral("home fax"),
                                       QStringLiteral("work fax"), QStringLiteral("pager"), QStringLiteral("other")};
    static const QStringList others = {QStringLiteral("home"), QStringLiteral("work"), QStringLiteral("other"),
                                       QStringLiteral("homepage")};
    return (kind == QLatin1String("TEL") ? phones : others).contains(label.toLower());
}

QString photoOf(const Component &card)
{
    const Property *photo = card.find(QStringLiteral("PHOTO"));
    if (!photo || photo->value.isEmpty()) {
        return QString();
    }
    const QString encoding = photo->param(QStringLiteral("ENCODING")).toUpper();
    if (encoding == QLatin1String("B") || encoding == QLatin1String("BASE64")) {
        QString type = photo->param(QStringLiteral("TYPE")).toLower();
        if (type.isEmpty()) {
            type = QStringLiteral("jpeg");
        }
        if (type.contains(QLatin1Char('/'))) {
            type = type.section(QLatin1Char('/'), 1);
        }
        return QStringLiteral("data:image/%1;base64,%2").arg(type, photo->value);
    }
    return photo->value;
}

QVariantMap read(const Component &card, const QString &source)
{
    QVariantMap map;
    const QString uid = card.value(QStringLiteral("UID"));
    map[QStringLiteral("source")] = source;
    map[QStringLiteral("uid")] = uid;
    map[QStringLiteral("key")] = source + QLatin1Char('|') + uid;
    const QStringList n = ContentLines::splitStructured(card.value(QStringLiteral("N")));
    map[QStringLiteral("last")] = n.value(0);
    map[QStringLiteral("first")] = n.value(1);
    map[QStringLiteral("middle")] = n.value(2);
    map[QStringLiteral("prefix")] = n.value(3);
    map[QStringLiteral("suffix")] = n.value(4);
    map[QStringLiteral("nickname")] = ContentLines::unescape(card.value(QStringLiteral("NICKNAME")));
    const QStringList org = ContentLines::splitStructured(card.value(QStringLiteral("ORG")));
    map[QStringLiteral("company")] = org.value(0);
    map[QStringLiteral("department")] = org.value(1);
    map[QStringLiteral("jobTitle")] = ContentLines::unescape(card.value(QStringLiteral("TITLE")));
    const bool isCompany = card.value(QStringLiteral("X-ABSHOWAS")).compare(QLatin1String("COMPANY"), Qt::CaseInsensitive) == 0;
    map[QStringLiteral("isCompany")] = isCompany;
    QString name = ContentLines::unescape(card.value(QStringLiteral("FN")));
    if (isCompany && !org.value(0).isEmpty()) {
        name = org.value(0);
    }
    if (name.trimmed().isEmpty()) {
        name = QStringList{n.value(1), n.value(2), n.value(0)}.join(QLatin1Char(' ')).simplified();
    }
    if (name.trimmed().isEmpty()) {
        name = org.value(0);
    }
    map[QStringLiteral("name")] = name;
    // By last name, as Contacts sorts at first; a company by its name.
    QString sortKey = isCompany ? org.value(0) : (n.value(0) + QLatin1Char(' ') + n.value(1)).trimmed();
    if (sortKey.isEmpty()) {
        sortKey = name;
    }
    map[QStringLiteral("sortKey")] = sortKey;
    map[QStringLiteral("photo")] = photoOf(card);

    const auto list = [&](const QString &kind) {
        QVariantList values;
        for (const Property *property : card.all(kind)) {
            if (!property->value.trimmed().isEmpty()) {
                values.append(QVariantMap{{QStringLiteral("label"), labelOf(*property, card)},
                                          {QStringLiteral("value"), ContentLines::unescape(property->value)}});
            }
        }
        return values;
    };
    map[QStringLiteral("phones")] = list(QStringLiteral("TEL"));
    map[QStringLiteral("emails")] = list(QStringLiteral("EMAIL"));
    map[QStringLiteral("urls")] = list(QStringLiteral("URL"));
    QVariantList addresses;
    for (const Property *property : card.all(QStringLiteral("ADR"))) {
        const QStringList parts = ContentLines::splitStructured(property->value);
        QString street = parts.value(2);
        if (!parts.value(1).isEmpty()) {
            street += QLatin1Char('\n') + parts.value(1);
        }
        addresses.append(QVariantMap{{QStringLiteral("label"), labelOf(*property, card)},
                                     {QStringLiteral("street"), street},
                                     {QStringLiteral("city"), parts.value(3)},
                                     {QStringLiteral("region"), parts.value(4)},
                                     {QStringLiteral("code"), parts.value(5)},
                                     {QStringLiteral("country"), parts.value(6)}});
    }
    map[QStringLiteral("addresses")] = addresses;
    const QDate birthday = ContentLines::readDate(card.value(QStringLiteral("BDAY")));
    map[QStringLiteral("birthday")] = birthday.isValid() ? QVariant(birthday) : QVariant();
    map[QStringLiteral("notes")] = ContentLines::unescape(card.value(QStringLiteral("NOTE")));
    QStringList groups;
    for (const Property *property : card.all(QStringLiteral("CATEGORIES"))) {
        for (const QString &group : ContentLines::splitStructured(property->value, QLatin1Char(','))) {
            if (!group.trimmed().isEmpty() && !groups.contains(group.trimmed())) {
                groups.append(group.trimmed());
            }
        }
    }
    map[QStringLiteral("groups")] = groups;
    return map;
}

// The lines save() writes, taken away first with whatever labels went with them.
void clearEdited(Component &card)
{
    static const QStringList edited = {QStringLiteral("N"),     QStringLiteral("FN"),       QStringLiteral("NICKNAME"),
                                       QStringLiteral("ORG"),   QStringLiteral("TITLE"),    QStringLiteral("TEL"),
                                       QStringLiteral("EMAIL"), QStringLiteral("URL"),      QStringLiteral("ADR"),
                                       QStringLiteral("BDAY"),  QStringLiteral("NOTE"),     QStringLiteral("CATEGORIES"),
                                       QStringLiteral("X-ABSHOWAS")};
    QStringList groups;
    for (const Property &property : card.properties) {
        if (edited.contains(property.name) && !property.group.isEmpty()) {
            groups.append(property.group);
        }
    }
    for (int i = card.properties.size() - 1; i >= 0; --i) {
        const Property &property = card.properties.at(i);
        if (edited.contains(property.name) || (!property.group.isEmpty() && groups.contains(property.group))) {
            card.properties.removeAt(i);
        }
    }
}
}

PimContacts::PimContacts(QObject *parent)
    : QObject(parent)
{
    m_later.setSingleShot(true);
    m_later.setInterval(120);
    connect(&m_later, &QTimer::timeout, this, &PimContacts::reload);
}

PimContacts::~PimContacts()
{
    for (const Client &each : std::as_const(m_clients)) {
        if (each.view) {
            g_signal_handlers_disconnect_by_data(each.view, &m_later);
            g_object_unref(each.view);
        }
        if (each.client) {
            g_object_unref(each.client);
        }
    }
}

void PimContacts::setSources(const QStringList &sources)
{
    if (sources == m_sources) {
        return;
    }
    m_sources = sources;
    Q_EMIT sourcesChanged();
    reload();
}

EBookClient *PimContacts::client(const QString &source)
{
    auto found = m_clients.find(source);
    if (found != m_clients.end()) {
        return found->client;
    }
    Client entry;
    ESourceRegistry *registry = Eds::registry();
    if (registry) {
        const Eds::Api &eds = Eds::api();
        if (ESource *object = eds.e_source_registry_ref_source(registry, source.toUtf8().constData())) {
            GError *failure = nullptr;
            EClient *opened = eds.e_book_client_connect_sync(object, 5, nullptr, &failure);
            g_object_unref(object);
            if (opened) {
                entry.client = reinterpret_cast<EBookClient *>(opened);
                if (eds.e_book_client_get_view_sync(entry.client, everything, &entry.view, nullptr, &failure) && entry.view) {
                    for (const char *signal : {"objects-added", "objects-modified", "objects-removed"}) {
                        g_signal_connect(entry.view, signal, G_CALLBACK(viewChanged), &m_later);
                    }
                    eds.e_book_client_view_start(entry.view, &failure);
                }
            }
            m_error = Eds::take(failure);
        }
    } else {
        m_error = Eds::error();
    }
    m_clients.insert(source, entry);
    return entry.client;
}

void PimContacts::refresh()
{
    for (const Client &each : std::as_const(m_clients)) {
        if (each.client) {
            GError *failure = nullptr;
            Eds::api().e_client_refresh_sync(reinterpret_cast<EClient *>(each.client), nullptr, &failure);
            g_clear_error(&failure);
        }
    }
    reload();
}

void PimContacts::reload()
{
    m_contacts.clear();
    m_cards.clear();
    const Eds::Api &eds = Eds::api();
    for (const QString &source : std::as_const(m_sources)) {
        EBookClient *opened = client(source);
        if (!opened) {
            continue;
        }
        GSList *list = nullptr;
        GError *failure = nullptr;
        if (!eds.e_book_client_get_contacts_sync(opened, everything, &list, nullptr, &failure)) {
            m_error = Eds::take(failure);
            continue;
        }
        for (GSList *each = list; each; each = each->next) {
            // vCard 3.0, as EDS keeps them.
            const QString text = Eds::fromUtf8Free(eds.e_vcard_to_string(static_cast<EVCard *>(each->data), 1));
            const Component card = Component::parse(text);
            // Evolution's contact lists are not people; Contacts has groups instead.
            if (card.value(QStringLiteral("X-EVOLUTION-LIST")).compare(QLatin1String("TRUE"), Qt::CaseInsensitive) == 0) {
                continue;
            }
            const QVariantMap map = read(card, source);
            m_cards.insert(map.value(QStringLiteral("key")).toString(), text);
            m_contacts.append(map);
        }
        g_slist_free_full(list, g_object_unref);
    }
    std::stable_sort(m_contacts.begin(), m_contacts.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("sortKey")).toString().localeAwareCompare(b.toMap().value(QStringLiteral("sortKey")).toString()) < 0;
    });
    Q_EMIT changed();
}

QString PimContacts::save(const QVariantMap &contact)
{
    const QString source = contact.value(QStringLiteral("source")).toString();
    const QString uid = contact.value(QStringLiteral("uid")).toString();
    const QString newSource = contact.value(QStringLiteral("newSource")).toString();
    const QString key = source + QLatin1Char('|') + uid;
    Component card;
    if (!uid.isEmpty() && m_cards.contains(key)) {
        card = Component::parse(m_cards.value(key));
    } else {
        card.kind = QStringLiteral("VCARD");
        card.set(QStringLiteral("VERSION"), QStringLiteral("3.0"));
        card.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
    }
    clearEdited(card);
    const auto value = [&](const char *name) {
        return contact.value(QString::fromLatin1(name)).toString().trimmed();
    };
    card.add({QString(), QStringLiteral("N"), {},
              ContentLines::joinStructured({value("last"), value("first"), value("middle"), value("prefix"), value("suffix")})});
    QString full = QStringList{value("prefix"), value("first"), value("middle"), value("last"), value("suffix")}.join(QLatin1Char(' ')).simplified();
    const bool isCompany = contact.value(QStringLiteral("isCompany")).toBool();
    if (full.isEmpty() || isCompany) {
        full = value("company").isEmpty() ? full : value("company");
    }
    card.add({QString(), QStringLiteral("FN"), {}, ContentLines::escape(full)});
    if (isCompany) {
        card.add({QString(), QStringLiteral("X-ABSHOWAS"), {}, QStringLiteral("COMPANY")});
    }
    if (!value("nickname").isEmpty()) {
        card.add({QString(), QStringLiteral("NICKNAME"), {}, ContentLines::escape(value("nickname"))});
    }
    if (!value("company").isEmpty() || !value("department").isEmpty()) {
        card.add({QString(), QStringLiteral("ORG"), {}, ContentLines::joinStructured({value("company"), value("department")})});
    }
    if (!value("jobTitle").isEmpty()) {
        card.add({QString(), QStringLiteral("TITLE"), {}, ContentLines::escape(value("jobTitle"))});
    }
    int item = 0;
    const auto addLabelled = [&](const QString &kind, const QString &label, const QString &text) {
        Property property;
        property.name = kind;
        property.value = text;
        const QString types = typesFor(label, kind);
        if (!types.isEmpty()) {
            property.params.append({QStringLiteral("TYPE"), types});
        }
        if (!label.isEmpty() && !standardLabel(label, kind)) {
            // A label of the user's own, as address books write it.
            property.group = QStringLiteral("waveos%1").arg(++item);
            card.add(property);
            card.add({property.group, QStringLiteral("X-ABLABEL"), {}, label});
            return;
        }
        card.add(property);
    };
    for (const auto &[field, kind] : {std::pair{"phones", "TEL"}, std::pair{"emails", "EMAIL"}, std::pair{"urls", "URL"}}) {
        for (const QVariant &each : contact.value(QString::fromLatin1(field)).toList()) {
            const QVariantMap entry = each.toMap();
            const QString text = entry.value(QStringLiteral("value")).toString().trimmed();
            if (!text.isEmpty()) {
                addLabelled(QString::fromLatin1(kind), entry.value(QStringLiteral("label")).toString(),
                            QString::fromLatin1(kind) == QLatin1String("URL") ? text : ContentLines::escape(text));
            }
        }
    }
    for (const QVariant &each : contact.value(QStringLiteral("addresses")).toList()) {
        const QVariantMap entry = each.toMap();
        const QStringList streetLines = entry.value(QStringLiteral("street")).toString().split(QLatin1Char('\n'));
        const QStringList parts = {QString(), streetLines.mid(1).join(QLatin1Char(' ')).trimmed(), streetLines.value(0).trimmed(),
                                   entry.value(QStringLiteral("city")).toString().trimmed(),
                                   entry.value(QStringLiteral("region")).toString().trimmed(),
                                   entry.value(QStringLiteral("code")).toString().trimmed(),
                                   entry.value(QStringLiteral("country")).toString().trimmed()};
        if (!parts.join(QString()).isEmpty()) {
            addLabelled(QStringLiteral("ADR"), entry.value(QStringLiteral("label")).toString(), ContentLines::joinStructured(parts));
        }
    }
    const QDate birthday = contact.value(QStringLiteral("birthday")).toDate();
    if (birthday.isValid()) {
        card.add({QString(), QStringLiteral("BDAY"), {}, birthday.toString(QStringLiteral("yyyy-MM-dd"))});
    }
    if (!contact.value(QStringLiteral("notes")).toString().isEmpty()) {
        card.add({QString(), QStringLiteral("NOTE"), {}, ContentLines::escape(contact.value(QStringLiteral("notes")).toString())});
    }
    const QStringList groups = contact.value(QStringLiteral("groups")).toStringList();
    if (!groups.isEmpty()) {
        card.add({QString(), QStringLiteral("CATEGORIES"), {}, ContentLines::joinStructured(groups, QLatin1Char(','))});
    }
    if (contact.contains(QStringLiteral("photo"))) {
        const QString photo = contact.value(QStringLiteral("photo")).toString();
        if (photo != photoOf(card)) {
            card.remove(QStringLiteral("PHOTO"));
            if (photo.startsWith(QLatin1String("data:"))) {
                const QString type = photo.section(QLatin1Char('/'), 1).section(QLatin1Char(';'), 0, 0).toUpper();
                card.add({QString(), QStringLiteral("PHOTO"), {{QStringLiteral("ENCODING"), QStringLiteral("b")}, {QStringLiteral("TYPE"), type}},
                          photo.section(QLatin1Char(','), 1)});
            } else if (!photo.isEmpty()) {
                card.add({QString(), QStringLiteral("PHOTO"), {{QStringLiteral("VALUE"), QStringLiteral("uri")}}, photo});
            }
        }
    }
    card.set(QStringLiteral("REV"), ContentLines::utcStamp(QDateTime::currentDateTimeUtc()));

    const Eds::Api &eds = Eds::api();
    const QString target = newSource.isEmpty() ? source : newSource;
    EBookClient *opened = client(target);
    if (!opened) {
        return QString();
    }
    EContact *object = eds.e_contact_new_from_vcard(card.serialize().toUtf8().constData());
    if (!object) {
        return QString();
    }
    GError *failure = nullptr;
    bool done = false;
    QString saved = card.value(QStringLiteral("UID"));
    if (uid.isEmpty() || target != source) {
        gchar *made = nullptr;
        done = eds.e_book_client_add_contact_sync(opened, object, 0, &made, nullptr, &failure);
        if (made) {
            saved = QString::fromUtf8(made);
        }
        g_free(made);
        if (done && target != source && !uid.isEmpty()) {
            remove(source, uid);
        }
    } else {
        done = eds.e_book_client_modify_contact_sync(opened, object, 0, nullptr, &failure);
    }
    g_object_unref(object);
    m_error = Eds::take(failure);
    if (!done) {
        Q_EMIT changed();
        return QString();
    }
    reload();
    return saved;
}

bool PimContacts::remove(const QString &source, const QString &uid)
{
    EBookClient *opened = client(source);
    if (!opened) {
        return false;
    }
    GError *failure = nullptr;
    const bool done = Eds::api().e_book_client_remove_contact_by_uid_sync(opened, uid.toUtf8().constData(), 0, nullptr, &failure);
    m_error = Eds::take(failure);
    reload();
    return done;
}

QString PimContacts::photoFrom(const QString &path) const
{
    QString file = path;
    if (file.startsWith(QLatin1String("file:"))) {
        file = QUrl(file).toLocalFile();
    }
    QImageReader reader(file);
    reader.setAutoTransform(true);
    QImage image = reader.read();
    if (image.isNull()) {
        return QString();
    }
    const int side = qMin(image.width(), image.height());
    image = image.copy((image.width() - side) / 2, (image.height() - side) / 2, side, side);
    image = image.scaled(512, 512, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB32);
    QByteArray bytes;
    QBuffer buffer(&bytes);
    buffer.open(QIODevice::WriteOnly);
    image.save(&buffer, "JPEG", 88);
    return QStringLiteral("data:image/jpeg;base64,") + QString::fromLatin1(bytes.toBase64());
}

QString PimContacts::cardColor(const QString &photo) const
{
    QImage image;
    if (photo.startsWith(QLatin1String("data:"))) {
        image.loadFromData(QByteArray::fromBase64(photo.section(QLatin1Char(','), 1).toLatin1()));
    } else if (!photo.isEmpty()) {
        image.load(photo.startsWith(QLatin1String("file:")) ? QUrl(photo).toLocalFile() : photo);
    }
    if (image.isNull()) {
        return QString();
    }
    // The average of the picture's middle, where the face is not: its edges.
    const QImage small = image.scaled(24, 24, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB32);
    qint64 r = 0, g = 0, b = 0, n = 0;
    for (int y = 0; y < small.height(); ++y) {
        for (int x = 0; x < small.width(); ++x) {
            if (x > 4 && x < 19 && y > 4 && y < 19) {
                continue;
            }
            const QRgb pixel = small.pixel(x, y);
            r += qRed(pixel);
            g += qGreen(pixel);
            b += qBlue(pixel);
            ++n;
        }
    }
    QColor average(int(r / n), int(g / n), int(b / n));
    // Soft: little saturation, a middle lightness, as the cards are.
    float h, s, l;
    average.getHslF(&h, &s, &l);
    return QColor::fromHslF(h < 0 ? 0 : h, qMin(s, 0.32f), qBound(0.55f, l, 0.68f)).name();
}

int PimContacts::importFile(const QString &path, const QString &source)
{
    QString file = path;
    if (file.startsWith(QLatin1String("file:"))) {
        file = QUrl(file).toLocalFile();
    }
    QFile input(file);
    EBookClient *opened = client(source);
    if (!opened || !input.open(QIODevice::ReadOnly)) {
        return 0;
    }
    const Eds::Api &eds = Eds::api();
    int count = 0;
    for (Component card : Component::parseAll(QString::fromUtf8(input.readAll()))) {
        if (card.kind != QLatin1String("VCARD")) {
            continue;
        }
        // A card already in the book is added again as a new one, as Contacts imports.
        card.set(QStringLiteral("UID"), QUuid::createUuid().toString(QUuid::WithoutBraces).toUpper());
        EContact *object = eds.e_contact_new_from_vcard(card.serialize().toUtf8().constData());
        if (!object) {
            continue;
        }
        GError *failure = nullptr;
        if (eds.e_book_client_add_contact_sync(opened, object, 0, nullptr, nullptr, &failure)) {
            ++count;
        }
        g_clear_error(&failure);
        g_object_unref(object);
    }
    reload();
    return count;
}

QString PimContacts::vcard(const QString &key) const
{
    Component card = Component::parse(m_cards.value(key));
    if (card.isNull()) {
        return QString();
    }
    // A photo EDS keeps as a file goes in the card itself, so it travels with it.
    if (Property *photo = card.find(QStringLiteral("PHOTO"))) {
        if (photo->value.startsWith(QLatin1String("file://"))) {
            QFile file(QUrl(photo->value).toLocalFile());
            if (file.open(QIODevice::ReadOnly)) {
                const QByteArray bytes = file.readAll();
                const QString mime = QMimeDatabase().mimeTypeForData(bytes).name();
                photo->params = {{QStringLiteral("ENCODING"), QStringLiteral("b")},
                                 {QStringLiteral("TYPE"), mime.section(QLatin1Char('/'), 1).toUpper()}};
                photo->value = QString::fromLatin1(bytes.toBase64());
            }
        }
    }
    return card.serialize();
}

bool PimContacts::exportFile(const QStringList &keys, const QString &path)
{
    QString file = path;
    if (file.startsWith(QLatin1String("file:"))) {
        file = QUrl(file).toLocalFile();
    }
    QFile output(file);
    if (!output.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    for (const QString &key : keys) {
        output.write(vcard(key).toUtf8());
    }
    return true;
}

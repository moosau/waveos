#include "Holidays.h"

#include <QList>
#include <QStringList>

#include <cstring>
#include <dlfcn.h>
#include <type_traits>

namespace
{
// KF6 Holidays' functions, by their Itanium C++ names. A member function is called as a
// plain function whose first argument is the object; one that returns a QString or a
// QList returns it the same way a plain function does.
struct Api {
    void (*regionNew)(void *self, const QString &code) = nullptr;
    void (*regionDelete)(void *self) = nullptr;
    bool (*regionValid)(const void *self) = nullptr;
    QString (*regionName)(const void *self) = nullptr;
    QString (*defaultRegion)(const QString &country, const QString &language) = nullptr;
    void (*holidayCopy)(void *self, const void *other) = nullptr;
    void (*holidayDelete)(void *self) = nullptr;
    QString (*holidayName)(const void *self) = nullptr;
    QDate (*holidayStart)(const void *self) = nullptr;
    QDate (*holidayEnd)(const void *self) = nullptr;
    QStringList (*holidayCategories)(const void *self) = nullptr;
} api;

// A KHolidays::Holiday: one pointer to its shared data, copied and freed by the library.
struct Holiday {
    void *d = nullptr;
    Holiday(const Holiday &other) { api.holidayCopy(this, &other); }
    Holiday &operator=(const Holiday &) = delete;
    ~Holiday() { api.holidayDelete(this); }
};
QList<Holiday> (*rawHolidays)(const void *self, const QDate &from, const QDate &to) = nullptr;

bool load()
{
    static int state = 0;
    if (state) {
        return state > 0;
    }
    state = -1;
    void *library = dlopen("libKF6Holidays.so.6", RTLD_NOW);
    if (!library) {
        return false;
    }
    const auto find = [library](auto &slot, const char *name) {
        slot = reinterpret_cast<std::remove_reference_t<decltype(slot)>>(dlsym(library, name));
        return slot != nullptr;
    };
    if (find(api.regionNew, "_ZN9KHolidays13HolidayRegionC1ERK7QString") && find(api.regionDelete, "_ZN9KHolidays13HolidayRegionD1Ev")
        && find(api.regionValid, "_ZNK9KHolidays13HolidayRegion7isValidEv")
        && find(api.regionName, "_ZNK9KHolidays13HolidayRegion4nameEv")
        && find(api.defaultRegion, "_ZN9KHolidays13HolidayRegion17defaultRegionCodeERK7QStringS3_")
        && find(api.holidayCopy, "_ZN9KHolidays7HolidayC1ERKS0_") && find(api.holidayDelete, "_ZN9KHolidays7HolidayD1Ev")
        && find(api.holidayName, "_ZNK9KHolidays7Holiday4nameEv")
        && find(api.holidayStart, "_ZNK9KHolidays7Holiday17observedStartDateEv")
        && find(api.holidayEnd, "_ZNK9KHolidays7Holiday15observedEndDateEv")
        && find(api.holidayCategories, "_ZNK9KHolidays7Holiday12categoryListEv")
        && find(rawHolidays, "_ZNK9KHolidays13HolidayRegion11rawHolidaysERK5QDateS3_")) {
        state = 1;
    }
    return state > 0;
}

// The region object is one pointer to its shared data; room is left for more.
constexpr int regionSize = 64;
}

Holidays::Holidays(QObject *parent)
    : QObject(parent)
{
    open();
}

Holidays::~Holidays()
{
    if (m_object) {
        api.regionDelete(m_object);
        ::operator delete(m_object);
    }
}

void Holidays::setRegion(const QString &region)
{
    if (region == m_region) {
        return;
    }
    m_region = region;
    open();
}

void Holidays::open()
{
    if (m_object) {
        api.regionDelete(m_object);
        ::operator delete(m_object);
        m_object = nullptr;
    }
    m_name.clear();
    if (load()) {
        const QString code = m_region.isEmpty() ? api.defaultRegion(QString(), QString()) : m_region;
        m_object = ::operator new(regionSize);
        memset(m_object, 0, regionSize);
        api.regionNew(m_object, code);
        if (!api.regionValid(m_object)) {
            api.regionDelete(m_object);
            ::operator delete(m_object);
            m_object = nullptr;
        } else {
            m_name = api.regionName(m_object) + QStringLiteral(" Holidays");
        }
    }
    Q_EMIT regionChanged();
}

QVariantList Holidays::between(const QDate &from, const QDate &to) const
{
    QVariantList found;
    if (!m_object || !from.isValid() || !to.isValid()) {
        return found;
    }
    const QList<Holiday> holidays = rawHolidays(m_object, from, to);
    for (const Holiday &holiday : holidays) {
        const QStringList categories = api.holidayCategories(&holiday);
        // The seasons and name days are left out, as a holiday calendar has neither.
        if (categories.contains(QLatin1String("seasonal")) || categories.contains(QLatin1String("nameday"))) {
            continue;
        }
        const QDate start = api.holidayStart(&holiday);
        const QDate end = api.holidayEnd(&holiday);
        const QString title = api.holidayName(&holiday);
        found.append(QVariantMap{{QStringLiteral("key"), QStringLiteral("holiday|") + start.toString(Qt::ISODate) + title},
                                 {QStringLiteral("title"), title},
                                 {QStringLiteral("start"), start.startOfDay()},
                                 {QStringLiteral("end"), (end.isValid() ? end : start).addDays(1).startOfDay()},
                                 {QStringLiteral("allDay"), true},
                                 {QStringLiteral("source"), QStringLiteral("holidays")},
                                 {QStringLiteral("readOnly"), true}});
    }
    return found;
}

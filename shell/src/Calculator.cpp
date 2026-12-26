#include "Calculator.h"

#include <QHash>
#include <QLocale>
#include <QRegularExpression>

#include <cmath>

namespace
{
// A number as Search shows it: to `significant` figures, in the locale's way of
// writing numbers, with nothing after the point that is not needed.
QString format(double value, int significant)
{
    if (value == 0) {
        return QStringLiteral("0");
    }
    const double size = std::fabs(value);
    if (size >= 1e15 || size < 1e-9) {
        return QLocale().toString(value, 'g', significant);
    }
    const int decimals = qBound(0, significant - 1 - int(std::floor(std::log10(size))), 12);
    QString text = QLocale().toString(value, 'f', decimals);
    const QString point = QLocale().decimalPoint();
    if (text.contains(point)) {
        while (text.endsWith(QLatin1Char('0'))) {
            text.chop(1);
        }
        if (text.endsWith(point)) {
            text.chop(point.size());
        }
    }
    return text == QStringLiteral("-0") ? QStringLiteral("0") : text;
}

// Reads a sum: + and -, × and ÷ (or * and /, or x between numbers), ^ for a power, % after
// a number for a hundredth of it ("of" after it multiplies), ! for a factorial, brackets,
// π and e, and the usual functions. Counts what it works out, so that a lone number is
// not taken for a sum.
class Parser
{
public:
    explicit Parser(const QString &text)
        : m_text(text)
    {
    }

    // The value of the whole text, or NaN where it is not a sum.
    double value()
    {
        const double result = sum();
        skip();
        if (!m_ok || m_at != m_text.size() || m_operations == 0 || !std::isfinite(result)) {
            return std::nan("");
        }
        return result;
    }

private:
    QChar peek()
    {
        skip();
        return m_at < m_text.size() ? m_text.at(m_at) : QChar();
    }
    void skip()
    {
        while (m_at < m_text.size() && m_text.at(m_at).isSpace()) {
            ++m_at;
        }
    }
    bool take(QChar c)
    {
        if (peek() == c) {
            ++m_at;
            return true;
        }
        return false;
    }
    // A word at this place, as a whole word (letters only), taken if it is `word`.
    bool takeWord(const QString &word)
    {
        skip();
        if (m_text.mid(m_at, word.size()).compare(word, Qt::CaseInsensitive) != 0) {
            return false;
        }
        const int end = m_at + int(word.size());
        if (end < m_text.size() && m_text.at(end).isLetter()) {
            return false;
        }
        m_at = end;
        return true;
    }
    // After an x, a number or a bracket: then the x is a times sign.
    bool operandFollows(int from) const
    {
        int at = from;
        while (at < m_text.size() && m_text.at(at).isSpace()) {
            ++at;
        }
        return at < m_text.size() && (m_text.at(at).isDigit() || m_text.at(at) == QLatin1Char('.') || m_text.at(at) == QLatin1Char('('));
    }

    double sum()
    {
        double result = product();
        for (;;) {
            if (take(QLatin1Char('+'))) {
                result += product();
            } else if (take(QLatin1Char('-')) || take(QChar(0x2212))) {
                result -= product();
            } else {
                return result;
            }
            ++m_operations;
        }
    }
    double product()
    {
        double result = power();
        for (;;) {
            const QChar c = peek();
            if (c == QLatin1Char('*') || c == QChar(0x00D7) || (c == QLatin1Char('x') && operandFollows(m_at + 1))) {
                ++m_at;
                result *= power();
            } else if (c == QLatin1Char('/') || c == QChar(0x00F7)) {
                ++m_at;
                const double by = power();
                if (by == 0) {
                    m_ok = false;
                }
                result /= by;
            } else {
                return result;
            }
            ++m_operations;
        }
    }
    double power()
    {
        const double base = signedValue();
        skip();
        if (take(QLatin1Char('^')) || (m_text.mid(m_at, 2) == QStringLiteral("**") && (m_at += 2, true))) {
            ++m_operations;
            // To the right first: 2^3^2 is 2^9.
            return std::pow(base, power());
        }
        return base;
    }
    double signedValue()
    {
        if (take(QLatin1Char('-')) || take(QChar(0x2212))) {
            return -signedValue();
        }
        if (take(QLatin1Char('+'))) {
            return signedValue();
        }
        double result = primary();
        for (;;) {
            if (take(QLatin1Char('%'))) {
                result /= 100;
                // "15% of 80".
                if (takeWord(QStringLiteral("of"))) {
                    result *= power();
                }
            } else if (take(QLatin1Char('!'))) {
                if (result < 0 || result > 170 || result != std::floor(result)) {
                    m_ok = false;
                    return 0;
                }
                double whole = 1;
                for (int n = 2; n <= int(result); ++n) {
                    whole *= n;
                }
                result = whole;
            } else {
                return result;
            }
            ++m_operations;
        }
    }
    double primary()
    {
        const QChar c = peek();
        if (c == QLatin1Char('(')) {
            ++m_at;
            const double inside = sum();
            if (!take(QLatin1Char(')'))) {
                m_ok = false;
            }
            return inside;
        }
        if (c.isDigit() || c == QLatin1Char('.')) {
            return number();
        }
        // π and e alone are not a sum: a search for "e" is a search.
        if (c == QChar(0x03C0)) {
            ++m_at;
            return M_PI;
        }
        if (c == QChar(0x221A)) {
            ++m_at;
            ++m_operations;
            return std::sqrt(signedValue());
        }
        if (c.isLetter()) {
            return named();
        }
        m_ok = false;
        return 0;
    }
    double number()
    {
        const int start = m_at;
        while (m_at < m_text.size() && (m_text.at(m_at).isDigit() || m_text.at(m_at) == QLatin1Char('.'))) {
            ++m_at;
        }
        // A power of ten written after it (1e3), where an e is followed by figures.
        if (m_at + 1 < m_text.size() && (m_text.at(m_at) == QLatin1Char('e') || m_text.at(m_at) == QLatin1Char('E'))) {
            int at = m_at + 1;
            if (m_text.at(at) == QLatin1Char('-') || m_text.at(at) == QLatin1Char('+')) {
                ++at;
            }
            if (at < m_text.size() && m_text.at(at).isDigit()) {
                m_at = at;
                while (m_at < m_text.size() && m_text.at(m_at).isDigit()) {
                    ++m_at;
                }
            }
        }
        bool ok = false;
        const double result = m_text.mid(start, m_at - start).toDouble(&ok);
        if (!ok) {
            m_ok = false;
        }
        return result;
    }
    double named()
    {
        const int start = m_at;
        while (m_at < m_text.size() && (m_text.at(m_at).isLetterOrNumber())) {
            ++m_at;
        }
        const QString name = m_text.mid(start, m_at - start).toLower();
        if (name == QLatin1String("pi")) {
            return M_PI;
        }
        if (name == QLatin1String("e")) {
            return M_E;
        }
        using Function = double (*)(double);
        static const QHash<QString, Function> functions{
            {QStringLiteral("sqrt"), [](double v) { return std::sqrt(v); }},
            {QStringLiteral("cbrt"), [](double v) { return std::cbrt(v); }},
            {QStringLiteral("sin"), [](double v) { return std::sin(v); }},
            {QStringLiteral("cos"), [](double v) { return std::cos(v); }},
            {QStringLiteral("tan"), [](double v) { return std::tan(v); }},
            {QStringLiteral("asin"), [](double v) { return std::asin(v); }},
            {QStringLiteral("acos"), [](double v) { return std::acos(v); }},
            {QStringLiteral("atan"), [](double v) { return std::atan(v); }},
            {QStringLiteral("sinh"), [](double v) { return std::sinh(v); }},
            {QStringLiteral("cosh"), [](double v) { return std::cosh(v); }},
            {QStringLiteral("tanh"), [](double v) { return std::tanh(v); }},
            {QStringLiteral("ln"), [](double v) { return std::log(v); }},
            {QStringLiteral("log"), [](double v) { return std::log10(v); }},
            {QStringLiteral("log2"), [](double v) { return std::log2(v); }},
            {QStringLiteral("exp"), [](double v) { return std::exp(v); }},
            {QStringLiteral("abs"), [](double v) { return std::fabs(v); }},
            {QStringLiteral("floor"), [](double v) { return std::floor(v); }},
            {QStringLiteral("ceil"), [](double v) { return std::ceil(v); }},
            {QStringLiteral("round"), [](double v) { return std::round(v); }},
        };
        const auto function = functions.constFind(name);
        if (function == functions.cend()) {
            m_ok = false;
            return 0;
        }
        ++m_operations;
        return (*function)(signedValue());
    }

    QString m_text;
    int m_at = 0;
    int m_operations = 0;
    bool m_ok = true;
};

// The units a conversion knows: what they are called, how Search writes them, their
// kind, and how many of the kind's own unit one is. Temperatures are worked out apart.
struct Unit {
    const char *names;
    const char *label;
    int kind;
    double size;
};
enum Kind { Length, Mass, Volume, Time, Data, Speed, Area, Temperature };
const Unit units[] = {
    {"mm,millimeter,millimeters,millimetre,millimetres", "mm", Length, 0.001},
    {"cm,centimeter,centimeters,centimetre,centimetres", "cm", Length, 0.01},
    {"m,meter,meters,metre,metres", "m", Length, 1},
    {"km,kilometer,kilometers,kilometre,kilometres", "km", Length, 1000},
    {"in,inch,inches,\"", "in", Length, 0.0254},
    {"ft,foot,feet,'", "ft", Length, 0.3048},
    {"yd,yard,yards", "yd", Length, 0.9144},
    {"mi,mile,miles", "mi", Length, 1609.344},
    {"nmi,nautical", "nmi", Length, 1852},
    {"mg,milligram,milligrams", "mg", Mass, 0.001},
    {"g,gram,grams", "g", Mass, 1},
    {"kg,kilo,kilos,kilogram,kilograms", "kg", Mass, 1000},
    {"t,tonne,tonnes", "t", Mass, 1e6},
    {"oz,ounce,ounces", "oz", Mass, 28.349523125},
    {"lb,lbs,pound,pounds", "lb", Mass, 453.59237},
    {"st,stone,stones", "st", Mass, 6350.29318},
    {"ml,milliliter,milliliters,millilitre,millilitres", "mL", Volume, 0.001},
    {"cl,centiliter,centiliters,centilitre,centilitres", "cL", Volume, 0.01},
    {"dl,deciliter,deciliters,decilitre,decilitres", "dL", Volume, 0.1},
    {"l,liter,liters,litre,litres", "L", Volume, 1},
    {"m3,m³", "m³", Volume, 1000},
    {"gal,gallon,gallons", "gal", Volume, 3.785411784},
    {"qt,quart,quarts", "qt", Volume, 0.946352946},
    {"pt,pint,pints", "pt", Volume, 0.473176473},
    {"cup,cups", "cups", Volume, 0.2365882365},
    {"floz", "fl oz", Volume, 0.0295735295625},
    {"tbsp,tablespoon,tablespoons", "tbsp", Volume, 0.01478676478125},
    {"tsp,teaspoon,teaspoons", "tsp", Volume, 0.00492892159375},
    {"ms,millisecond,milliseconds", "ms", Time, 0.001},
    {"s,sec,secs,second,seconds", "s", Time, 1},
    {"min,mins,minute,minutes", "min", Time, 60},
    {"h,hr,hrs,hour,hours", "h", Time, 3600},
    {"d,day,days", "days", Time, 86400},
    {"wk,week,weeks", "weeks", Time, 604800},
    {"mo,month,months", "months", Time, 2629746},
    {"yr,yrs,year,years", "years", Time, 31556952},
    {"bit,bits", "bits", Data, 0.125},
    {"b,byte,bytes", "bytes", Data, 1},
    {"kb,kilobyte,kilobytes", "KB", Data, 1e3},
    {"mb,megabyte,megabytes", "MB", Data, 1e6},
    {"gb,gigabyte,gigabytes", "GB", Data, 1e9},
    {"tb,terabyte,terabytes", "TB", Data, 1e12},
    {"kib", "KiB", Data, 1024},
    {"mib", "MiB", Data, 1048576},
    {"gib", "GiB", Data, 1073741824},
    {"tib", "TiB", Data, 1099511627776.0},
    {"m/s,mps", "m/s", Speed, 1},
    {"km/h,kmh,kph", "km/h", Speed, 1 / 3.6},
    {"mph", "mph", Speed, 0.44704},
    {"kn,kt,knot,knots", "kn", Speed, 0.514444},
    {"ft/s,fps", "ft/s", Speed, 0.3048},
    {"m2,m²,sqm", "m²", Area, 1},
    {"cm2,cm²", "cm²", Area, 1e-4},
    {"km2,km²", "km²", Area, 1e6},
    {"ft2,ft²,sqft", "ft²", Area, 0.09290304},
    {"mi2,mi²", "mi²", Area, 2589988.110336},
    {"acre,acres", "acres", Area, 4046.8564224},
    {"ha,hectare,hectares", "ha", Area, 1e4},
    {"c,°c,celsius,centigrade", "°C", Temperature, 0},
    {"f,°f,fahrenheit", "°F", Temperature, 1},
    {"k,kelvin,kelvins", "K", Temperature, 2},
};

const Unit *unitNamed(const QString &name)
{
    const QString key = name.trimmed().toLower();
    for (const Unit &unit : units) {
        if (QString::fromUtf8(unit.names).split(QLatin1Char(',')).contains(key)) {
            return &unit;
        }
    }
    return nullptr;
}

double toCelsius(double value, double scale)
{
    return scale == 1 ? (value - 32) * 5 / 9 : scale == 2 ? value - 273.15 : value;
}
double fromCelsius(double value, double scale)
{
    return scale == 1 ? value * 9 / 5 + 32 : scale == 2 ? value + 273.15 : value;
}

// The sum as Search writes it back: × and ÷, a real minus, a space round each sign.
QString written(QString text)
{
    text = text.trimmed();
    text.replace(QStringLiteral("**"), QStringLiteral("^"));
    text.replace(QLatin1Char('*'), QChar(0x00D7));
    text.replace(QLatin1Char('/'), QChar(0x00F7));
    text.replace(QRegularExpression(QStringLiteral("(?<=[\\d)\\s])x(?=\\s*[\\d.(])")), QString(QChar(0x00D7)));
    text.replace(QRegularExpression(QStringLiteral("\\s*([+\\x{00D7}\\x{00F7}])\\s*")), QStringLiteral(" \\1 "));
    text.replace(QRegularExpression(QStringLiteral("(?<=[\\d)%!])\\s*-\\s*")), QStringLiteral(" − "));
    return text.simplified();
}
}

Calculator::Calculator(QObject *parent)
    : QObject(parent)
{
}

QVariantMap Calculator::evaluate(const QString &text) const
{
    const QString input = text.trimmed();
    if (input.isEmpty() || input.size() > 200) {
        return {};
    }

    // A conversion: a number, a unit, "in" (or "to", "as", "="), and a unit of the same kind.
    static const QRegularExpression conversion(
        QStringLiteral("^([-+]?(?:\\d+(?:\\.\\d*)?|\\.\\d+))\\s*([^\\d\\s][^\\s]*)\\s+(?:in|to|as|into|=)\\s+([^\\s]+)$"),
        QRegularExpression::CaseInsensitiveOption);
    const QRegularExpressionMatch match = conversion.match(input);
    if (match.hasMatch()) {
        const Unit *from = unitNamed(match.captured(2));
        const Unit *to = unitNamed(match.captured(3));
        if (from && to && from->kind == to->kind && from != to) {
            const double amount = match.captured(1).toDouble();
            const double result = from->kind == Temperature ? fromCelsius(toCelsius(amount, from->size), to->size)
                                                            : amount * from->size / to->size;
            if (std::isfinite(result)) {
                const QString expression = format(amount, 10) + QLatin1Char(' ') + QString::fromUtf8(from->label);
                const QString answer = format(result, 6) + QLatin1Char(' ') + QString::fromUtf8(to->label);
                return {
                    {QStringLiteral("kind"), QStringLiteral("conversion")},
                    {QStringLiteral("expression"), expression},
                    {QStringLiteral("result"), answer},
                    {QStringLiteral("text"), expression + QStringLiteral(" = ") + answer},
                };
            }
        }
        return {};
    }

    // A sum.
    Parser parser(input);
    const double result = parser.value();
    if (std::isnan(result)) {
        return {};
    }
    const QString expression = written(input);
    const QString answer = format(result, 10);
    return {
        {QStringLiteral("kind"), QStringLiteral("calculation")},
        {QStringLiteral("expression"), expression},
        {QStringLiteral("result"), answer},
        {QStringLiteral("text"), expression + QStringLiteral(" = ") + answer},
    };
}

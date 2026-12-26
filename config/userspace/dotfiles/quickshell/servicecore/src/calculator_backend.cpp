#include "calculator_backend.h"

#include <QRegularExpression>
#include <QVariantMap>
#include <cmath>
#include <string>
#include <string_view>
#include <vector>

namespace {

struct Token {
    enum Kind { Num, Op, Fn } kind;
    double num = 0.0;
    std::string text;
};

double applyMathFn(std::string_view fn, double arg, bool &ok) {
    if (fn == "sqrt") return std::sqrt(arg);
    if (fn == "cbrt") return std::cbrt(arg);
    if (fn == "sin") return std::sin(arg);
    if (fn == "cos") return std::cos(arg);
    if (fn == "tan") return std::tan(arg);
    if (fn == "asin") return std::asin(arg);
    if (fn == "acos") return std::acos(arg);
    if (fn == "atan") return std::atan(arg);
    if (fn == "log") return std::log10(arg);
    if (fn == "ln") return std::log(arg);
    if (fn == "abs") return std::abs(arg);
    if (fn == "round") return std::round(arg);
    if (fn == "floor") return std::floor(arg);
    if (fn == "ceil") return std::ceil(arg);
    ok = false;
    return 0.0;
}

bool isMathFn(std::string_view id) {
    static constexpr std::string_view kFns[] = {
        "sqrt", "cbrt", "sin", "cos", "tan",
        "asin", "acos", "atan", "log", "ln",
        "abs", "round", "floor", "ceil"
    };
    for (auto f : kFns) {
        if (f == id) return true;
    }
    return false;
}

class Parser {
public:
    explicit Parser(const std::vector<Token> &tokens) : m_tokens(tokens) {}

    double parseExpr() {
        double val = parseTerm();
        while (m_ok && m_pos < m_tokens.size() && (m_tokens[m_pos].text == "+" || m_tokens[m_pos].text == "-")) {
            const bool add = (m_tokens[m_pos++].text == "+");
            const double rhs = parseTerm();
            val = add ? (val + rhs) : (val - rhs);
        }
        return val;
    }

    bool ok() const noexcept { return m_ok; }
    bool atEnd() const noexcept { return m_pos == m_tokens.size(); }

private:
    double parseTerm() {
        double val = parsePower();
        while (m_ok && m_pos < m_tokens.size() && (m_tokens[m_pos].text == "*" || m_tokens[m_pos].text == "/")) {
            const bool mul = (m_tokens[m_pos++].text == "*");
            const double rhs = parsePower();
            val = mul ? (val * rhs) : (val / rhs);
        }
        return val;
    }

    double parsePower() {
        const double base = parseFactor();
        if (m_ok && m_pos < m_tokens.size() && m_tokens[m_pos].text == "**") {
            ++m_pos;
            return std::pow(base, parsePower());
        }
        return base;
    }

    double parseFactor() {
        if (!m_ok || m_pos >= m_tokens.size()) {
            m_ok = false;
            return 0.0;
        }
        const Token &t = m_tokens[m_pos++];
        if (t.kind == Token::Num) return t.num;
        if (t.kind == Token::Op && t.text == "+") return parseFactor();
        if (t.kind == Token::Op && t.text == "-") return -parseFactor();
        if (t.kind == Token::Op && t.text == "(") {
            const double val = parseExpr();
            if (!m_ok || m_pos >= m_tokens.size() || m_tokens[m_pos++].text != ")") {
                m_ok = false;
                return 0.0;
            }
            return val;
        }
        if (t.kind == Token::Fn) {
            if (m_pos >= m_tokens.size() || m_tokens[m_pos++].text != "(") {
                m_ok = false;
                return 0.0;
            }
            const double arg = parseExpr();
            if (!m_ok || m_pos >= m_tokens.size() || m_tokens[m_pos++].text != ")") {
                m_ok = false;
                return 0.0;
            }
            return applyMathFn(t.text, arg, m_ok);
        }
        m_ok = false;
        return 0.0;
    }

    const std::vector<Token> &m_tokens;
    size_t m_pos = 0;
    bool m_ok = true;
};

struct UnitEntry {
    std::string_view name;
    double factor;
};

struct UnitTable {
    const char *badge;
    const UnitEntry *entries;
    size_t count;
};

static constexpr UnitEntry kLengthUnits[] = {
    {"m", 1.0}, {"meter", 1.0}, {"meters", 1.0},
    {"km", 1000.0}, {"cm", 0.01}, {"mm", 0.001},
    {"mi", 1609.34}, {"mile", 1609.34}, {"miles", 1609.34},
    {"ft", 0.3048}, {"foot", 0.3048}, {"feet", 0.3048},
    {"in", 0.0254}, {"inch", 0.0254}, {"inches", 0.0254},
    {"yd", 0.9144}, {"yard", 0.9144}, {"yards", 0.9144},
};
static constexpr UnitEntry kMassUnits[] = {
    {"g", 1.0}, {"gram", 1.0}, {"grams", 1.0},
    {"kg", 1000.0}, {"mg", 0.001},
    {"lb", 453.592}, {"lbs", 453.592}, {"pound", 453.592}, {"pounds", 453.592},
    {"oz", 28.3495}, {"ounce", 28.3495}, {"ounces", 28.3495},
};
static constexpr UnitEntry kDataUnits[] = {
    {"b", 1.0}, {"byte", 1.0}, {"bytes", 1.0},
    {"kb", 1000.0}, {"mb", 1e6}, {"gb", 1e9}, {"tb", 1e12},
    {"kib", 1024.0}, {"mib", 1048576.0}, {"gib", 1073741824.0}, {"tib", 1099511627776.0},
};
static constexpr UnitEntry kTimeUnits[] = {
    {"ms", 0.001},
    {"s", 1.0}, {"sec", 1.0}, {"secs", 1.0}, {"second", 1.0}, {"seconds", 1.0},
    {"min", 60.0}, {"mins", 60.0}, {"minute", 60.0}, {"minutes", 60.0},
    {"h", 3600.0}, {"hr", 3600.0}, {"hrs", 3600.0}, {"hour", 3600.0}, {"hours", 3600.0},
    {"d", 86400.0}, {"day", 86400.0}, {"days", 86400.0},
    {"wk", 604800.0}, {"week", 604800.0}, {"weeks", 604800.0},
};
static constexpr UnitTable kUnitTables[] = {
    {"LENGTH", kLengthUnits, sizeof(kLengthUnits) / sizeof(UnitEntry)},
    {"MASS", kMassUnits, sizeof(kMassUnits) / sizeof(UnitEntry)},
    {"DATA", kDataUnits, sizeof(kDataUnits) / sizeof(UnitEntry)},
    {"TIME", kTimeUnits, sizeof(kTimeUnits) / sizeof(UnitEntry)},
};

bool findUnit(const UnitTable &tbl, std::string_view unit, double &outFactor) {
    for (size_t i = 0; i < tbl.count; ++i) {
        if (tbl.entries[i].name == unit) {
            outFactor = tbl.entries[i].factor;
            return true;
        }
    }
    return false;
}

QString formatCompactNumber(double val, int decimals) {
    QString s = QString::number(val, 'f', decimals);
    while (s.contains(QLatin1Char('.')) && (s.endsWith(QLatin1Char('0')) || s.endsWith(QLatin1Char('.')))) {
        if (s.endsWith(QLatin1Char('.'))) {
            s.chop(1);
            break;
        }
        s.chop(1);
    }
    return s;
}

} // namespace

QVariant CalculatorBackend::evalMathStatic(const QString &raw) {
    if (raw.size() < 2) return {};
    const QString trimmed = raw.trimmed();
    QString clean = trimmed.toLower();
    static const QRegularExpression wsRe(QStringLiteral("\\s+"));
    static const QRegularExpression pctOfRe(QStringLiteral("(\\d+(?:\\.\\d+)?)%of(\\d+(?:\\.\\d+)?)"));
    static const QRegularExpression pctRe(QStringLiteral("(\\d+(?:\\.\\d+)?)%"));
    clean.remove(wsRe);
    clean.replace(pctOfRe, QStringLiteral("(\\1*\\2/100)"));
    clean.replace(pctRe, QStringLiteral("(\\1/100)"));

    const std::string s = clean.toUtf8().toStdString();
    std::vector<Token> tokens;
    size_t i = 0;
    while (i < s.size()) {
        const char c = s[i];
        if ((c >= '0' && c <= '9') || c == '.') {
            std::string num;
            int dots = 0;
            while (i < s.size() && ((s[i] >= '0' && s[i] <= '9') || s[i] == '.')) {
                if (s[i] == '.' && ++dots > 1) return {};
                num.push_back(s[i++]);
            }
            if (num == ".") return {};
            bool ok = false;
            const double val = QString::fromStdString(num).toDouble(&ok);
            if (!ok) return {};
            tokens.push_back({Token::Num, val, {}});
        } else if (c == '*' && i + 1 < s.size() && s[i + 1] == '*') {
            tokens.push_back({Token::Op, 0.0, "**"});
            i += 2;
        } else if (c == '^') {
            tokens.push_back({Token::Op, 0.0, "**"});
            ++i;
        } else if (c == '+' || c == '-' || c == '*' || c == '/' || c == '(' || c == ')') {
            tokens.push_back({Token::Op, 0.0, std::string(1, c)});
            ++i;
        } else if (c >= 'a' && c <= 'z') {
            std::string id;
            while (i < s.size() && s[i] >= 'a' && s[i] <= 'z') id.push_back(s[i++]);
            if (id == "pi") tokens.push_back({Token::Num, M_PI, {}});
            else if (id == "e") tokens.push_back({Token::Num, M_E, {}});
            else if (isMathFn(id)) tokens.push_back({Token::Fn, 0.0, id});
            else return {};
        } else {
            return {};
        }
    }
    if (tokens.empty()) return {};

    Parser p(tokens);
    const double res = p.parseExpr();
    if (!p.ok() || !p.atEnd() || !std::isfinite(res)) return {};
    const QString formatted = (std::floor(res) == res && std::abs(res) < 1e15)
        ? QString::number(static_cast<long long>(res))
        : formatCompactNumber(res, 6);
    QVariantMap out;
    out.insert(QStringLiteral("expression"), trimmed);
    out.insert(QStringLiteral("result"), formatted);
    out.insert(QStringLiteral("fullText"), trimmed + QStringLiteral(" = ") + formatted);
    return out;
}

QVariant CalculatorBackend::evalConversionStatic(const QString &query) {
    if (query.isEmpty()) return {};
    const QString q = query.trimmed().toLower();
    static const QRegularExpression re1(QStringLiteral("^(-?\\d+(?:\\.\\d+)?)\\s*([a-z°]+)\\s*(?:to|in|=)\\s*([a-z°]+)$"));
    static const QRegularExpression re2(QStringLiteral("^(-?\\d+(?:\\.\\d+)?)\\s*([a-z°]+)\\s+([a-z°]+)$"));
    QRegularExpressionMatch m = re1.match(q);
    if (!m.hasMatch()) m = re2.match(q);
    if (!m.hasMatch()) return {};

    const double val = m.captured(1).toDouble();
    const QString from = m.captured(2);
    const QString to = m.captured(3);

    const bool fromC = (from == QStringLiteral("c") || from == QStringLiteral("°c") || from == QStringLiteral("celsius"));
    const bool toF = (to == QStringLiteral("f") || to == QStringLiteral("°f") || to == QStringLiteral("fahrenheit"));
    const bool fromF = (from == QStringLiteral("f") || from == QStringLiteral("°f") || from == QStringLiteral("fahrenheit"));
    const bool toC = (to == QStringLiteral("c") || to == QStringLiteral("°c") || to == QStringLiteral("celsius"));

    if (fromC && toF) {
        const QString res = QString::number((val * 9.0 / 5.0) + 32.0, 'f', 1);
        QVariantMap out;
        out.insert(QStringLiteral("title"), res + QStringLiteral(" °F"));
        out.insert(QStringLiteral("subtitle"), QString::number(val) + QStringLiteral(" °C = ") + res + QStringLiteral(" °F"));
        out.insert(QStringLiteral("result"), res);
        out.insert(QStringLiteral("badge"), QStringLiteral("TEMP"));
        return out;
    }
    if (fromF && toC) {
        const QString res = QString::number((val - 32.0) * 5.0 / 9.0, 'f', 1);
        QVariantMap out;
        out.insert(QStringLiteral("title"), res + QStringLiteral(" °C"));
        out.insert(QStringLiteral("subtitle"), QString::number(val) + QStringLiteral(" °F = ") + res + QStringLiteral(" °C"));
        out.insert(QStringLiteral("result"), res);
        out.insert(QStringLiteral("badge"), QStringLiteral("TEMP"));
        return out;
    }

    const std::string fromS = from.toUtf8().toStdString();
    const std::string toS = to.toUtf8().toStdString();
    for (const auto &tbl : kUnitTables) {
        double fFrom = 0.0, fTo = 0.0;
        if (findUnit(tbl, fromS, fFrom) && findUnit(tbl, toS, fTo)) {
            const double resVal = (val * fFrom) / fTo;
            const QString resStr = formatCompactNumber(resVal, std::abs(resVal) >= 100.0 ? 2 : 4) + QLatin1Char(' ') + to;
            QVariantMap out;
            out.insert(QStringLiteral("title"), resStr);
            out.insert(QStringLiteral("subtitle"), QString::number(val) + QLatin1Char(' ') + from + QStringLiteral(" = ") + resStr);
            out.insert(QStringLiteral("result"), resStr);
            out.insert(QStringLiteral("badge"), QString::fromLatin1(tbl.badge));
            return out;
        }
    }
    return {};
}

QVariant CalculatorBackend::evaluateMath(const QString &raw) const {
    return evalMathStatic(raw);
}

QVariant CalculatorBackend::evaluateConversion(const QString &query) const {
    return evalConversionStatic(query);
}

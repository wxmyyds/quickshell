#include "config.h"

#include <QLocale>
#include <QStringList>
#include <QStringView>
#include <algorithm>
#include <cmath>
#include <utility>

namespace Clavis::NiriConfig {

Node::Node(QString name, Array args, Object props, QList<Node> children)
    : name(std::move(name)), args(std::move(args)), props(std::move(props)), children(std::move(children))
{}

namespace {
constexpr int maxDepth = 256;

bool newline(QChar c)
{
    return c == '\n' || c == '\r' || c == '\f' || c == u'\u0085' || c == u'\u2028' || c == u'\u2029';
}

bool space(QChar c) { return c == '\t' || c == u'\ufeff' || c.category() == QChar::Separator_Space; }

bool identChar(QChar c)
{
    return c > ' ' && !space(c) && !newline(c) && !QStringView(u"\\/(){}<>;[]=,\"").contains(c);
}

bool keyword(const QString &s) { return s == "true" || s == "false" || s == "null"; }

int digit(QChar c)
{
    if (c >= '0' && c <= '9')
        return c.unicode() - '0';
    if (c >= 'a' && c <= 'f')
        return c.unicode() - 'a' + 10;
    if (c >= 'A' && c <= 'F')
        return c.unicode() - 'A' + 10;
    return 16;
}

bool numberStart(QStringView s)
{
    if (s.isEmpty())
        return false;
    const int i = s.front() == '+' || s.front() == '-' ? 1 : 0;
    return s.size() > i && digit(s.at(i)) < 10;
}

// Keep a single cursor in the original UTF-16 text. Only active nodes are exposed to editors;
// comments and slash-dashed entries are consumed, never reconstructed to edit adjacent nodes.
class Reader {
  public:
    explicit Reader(QStringView text) : source(text) {}

    QList<Node> nodes(int depth = 0)
    {
        if (depth > maxDepth)
            error("Child blocks nested too deeply");
        QList<Node> result;
        for (;;) {
            whitespace();
            if (lineEnd())
                continue;
            if (atEnd() || peek() == '}') {
                if (depth == 0 && !atEnd())
                    error("Unexpected closing brace");
                if (depth != 0 && atEnd())
                    error("Unterminated child block");
                return result;
            }
            const bool disabled = slashDash();
            Node item = node(depth);
            if (!disabled)
                result.append(std::move(item));
        }
    }

  private:
    QStringView source;
    qsizetype pos = 0;

    [[noreturn]] void error(const QString &message) const
    {
        qsizetype line = 1, column = 1;
        for (qsizetype i = 0; i < pos; ++i) {
            if (newline(source[i])) {
                if (source[i] == '\r' && i + 1 < pos && source[i + 1] == '\n')
                    ++i;
                ++line;
                column = 1;
            } else if (!source[i].isLowSurrogate()) {
                ++column;
            }
        }
        fail(QString("%1:%2 parse error: %3").arg(line).arg(column).arg(message));
    }

    bool atEnd() const { return pos == source.size(); }
    QChar peek() const { return atEnd() ? QChar() : source.at(pos); }

    bool take(QChar ch)
    {
        if (peek() != ch)
            return false;
        ++pos;
        return true;
    }

    bool take(QStringView token)
    {
        if (!source.sliced(pos).startsWith(token))
            return false;
        pos += token.size();
        return true;
    }

    bool lineEnd()
    {
        const bool comment = take(u"//");
        if (comment) {
            while (!atEnd() && !newline(peek()))
                ++pos;
        }
        if (!newline(peek()))
            return comment;
        if (source[pos++] == '\r')
            take('\n');
        return true;
    }

    void whitespace()
    {
        for (;;) {
            while (space(peek()))
                ++pos;
            if (!take(u"/*"))
                return;
            qsizetype level = 1;
            while (level) {
                if (atEnd())
                    error("Unterminated block comment");
                if (take(u"/*"))
                    ++level;
                else if (take(u"*/"))
                    --level;
                else
                    ++pos;
            }
        }
    }

    bool nodeSpace()
    {
        const auto start = pos;
        whitespace();
        while (take('\\')) {
            whitespace();
            if (!lineEnd())
                error("Expected a line break after backslash");
            whitespace();
        }
        return pos != start;
    }

    bool slashDash()
    {
        if (!take(u"/-"))
            return false;
        nodeSpace();
        return true;
    }

    char32_t unicodeEscape()
    {
        if (!take('{'))
            error("Expected { after Unicode escape");
        const auto start = pos;
        char32_t code = 0;
        while (digit(peek()) < 16 && pos - start < 6)
            code = code * 16 + digit(source[pos++]);
        if (pos == start || !take('}') || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff))
            error("Invalid Unicode escape");
        return code;
    }

    // A null QString means there was no string; "" is a valid argument, property key or tag.
    QString string()
    {
        if (peek() == 'r') {
            auto quote = pos + 1;
            while (quote < source.size() && source[quote] == '#')
                ++quote;
            if (quote == source.size() || source[quote] != '"')
                return {};
            const auto hashes = source.sliced(pos + 1, quote - pos - 1);
            pos = quote + 1;
            const auto start = pos;
            while (!atEnd()) {
                const auto end = pos;
                if (source[pos++] == '"' && take(hashes))
                    return source.sliced(start, end - start).toString();
            }
            error("Unterminated raw string");
        }
        if (!take('"'))
            return {};
        QString result = QStringLiteral("");
        while (!atEnd()) {
            if (take('"'))
                return result;
            if (!take('\\')) {
                result += source[pos++];
                continue;
            }
            if (atEnd())
                error("Unterminated escape sequence");
            const QChar escaped = source[pos++];
            switch (escaped.unicode()) {
            case '"':
            case '/':
            case '\\':
                result += escaped;
                break;
            case 'n':
                result += '\n';
                break;
            case 'r':
                result += '\r';
                break;
            case 't':
                result += '\t';
                break;
            case 'b':
                result += '\b';
                break;
            case 'f':
                result += '\f';
                break;
            case 'u':
                result += QChar::fromUcs4(unicodeEscape());
                break;
            default:
                error("Invalid string escape");
            }
        }
        error("Unterminated string");
    }

    QString word()
    {
        const auto start = pos;
        while (identChar(peek()))
            ++pos;
        if (pos == start || numberStart(source.sliced(start)))
            error("Expected an identifier");
        return source.sliced(start, pos - start).toString();
    }

    QString identifier()
    {
        QString name = string();
        if (!name.isNull())
            return name;
        name = word();
        if (keyword(name))
            error("Keywords must be quoted as identifiers");
        return name;
    }

    QString tag()
    {
        if (!take('('))
            return {};
        QString name = identifier();
        if (!take(')'))
            error("Expected ) after tag");
        return name;
    }

    void digits(int base)
    {
        if (digit(peek()) >= base)
            error("Expected a digit");
        do {
            ++pos;
        } while (peek() == '_' || digit(peek()) < base);
    }

    QJsonValue number()
    {
        const auto start = pos;
        if (peek() == '+' || peek() == '-')
            ++pos;
        const auto prefix = pos;
        int base = 10;
        if (take(u"0x"))
            base = 16;
        else if (take(u"0o"))
            base = 8;
        else if (take(u"0b"))
            base = 2;
        digits(base);
        bool real = false;
        if (base == 10 && take('.')) {
            real = true;
            digits(10);
        }
        if (base == 10 && (take('e') || take('E'))) {
            real = true;
            if (peek() == '+' || peek() == '-')
                ++pos;
            digits(10);
        }
        QString token = source.sliced(start, pos - start).toString();
        if (base != 10)
            token.remove(prefix - start, 2);
        token.remove('_');
        bool ok = false;
        if (real) {
            const double value = token.toDouble(&ok);
            if (!ok || !std::isfinite(value))
                error("Floating-point number out of range");
            return value;
        }
        const auto value = token.toLongLong(&ok, base);
        if (!ok)
            error("Integer out of range");
        return value;
    }

    QJsonValue value(QString &annotation, QString *property = nullptr)
    {
        annotation = tag();
        if (numberStart(source.sliced(pos)))
            return number();
        const QString quoted = string();
        const QString token = quoted.isNull() ? word() : quoted;
        // Only an untagged identifier followed immediately by '=' introduces a property.
        if (property && annotation.isNull() && (!quoted.isNull() || !keyword(token)) && take('=')) {
            *property = token;
            return value(annotation);
        }
        if (!quoted.isNull())
            return quoted;
        if (token == "null")
            return QJsonValue(QJsonValue::Null);
        if (token == "true" || token == "false")
            return token == "true";
        error("Expected a KDL value; strings must be quoted");
    }

    void entity(Node &item, bool disabled)
    {
        QString key, annotation;
        const auto scalar = value(annotation, &key);
        if (disabled)
            return;
        if (key.isNull()) {
            item.args.append(scalar);
            item.argTags.append(annotation);
        } else {
            // KDL v1 uses the final value (and its tag) for repeated keys.
            item.props.insert(key, scalar);
            if (annotation.isNull())
                item.propTags.remove(key);
            else
                item.propTags.insert(key, annotation);
        }
    }

    Node node(int depth)
    {
        Node item;
        item.start = pos;
        item.tag = tag();
        item.name = identifier();
        for (;;) {
            const bool separated = nodeSpace();
            const bool disabled = slashDash();
            if (take('{')) {
                auto children = nodes(depth + 1);
                if (!disabled) {
                    item.children = std::move(children);
                    item.childrenEnd = pos;
                }
                ++pos; // nodes() stopped at the matching brace
                nodeSpace();
                break;
            }
            if (!separated || atEnd() || peek() == ';' || peek() == '}' || newline(peek()) || peek() == '/') {
                if (disabled)
                    error("Expected a value or child block after /-");
                break;
            }
            entity(item, disabled);
        }
        if (!atEnd() && peek() != '}' && !take(';') && !lineEnd())
            error("Expected a node terminator");
        item.end = pos;
        return item;
    }
};

QString quote(const QString &s)
{
    QString result = "\"";
    for (const auto c : s) {
        switch (c.unicode()) {
        case '"':
            result += "\\\"";
            break;
        case '\\':
            result += "\\\\";
            break;
        case '\n':
            result += "\\n";
            break;
        case '\r':
            result += "\\r";
            break;
        case '\t':
            result += "\\t";
            break;
        case '\b':
            result += "\\b";
            break;
        case '\f':
            result += "\\f";
            break;
        default:
            if (c.unicode() < 0x20 || newline(c))
                result += "\\u{" + QString::number(c.unicode(), 16) + '}';
            else
                result += c;
        }
    }
    return result + '"';
}

QString ident(const QString &s)
{
    if (s.isEmpty() || keyword(s) || numberStart(s) || !std::all_of(s.cbegin(), s.cend(), identChar))
        return quote(s);
    return s;
}

QString renderTag(const QString &tag) { return tag.isNull() ? QString() : '(' + ident(tag) + ')'; }

QString renderValue(const QJsonValue &value)
{
    if (value.isNull())
        return "null";
    if (value.isBool())
        return value.toBool() ? "true" : "false";
    if (value.isString())
        return quote(value.toString());
    if (value.isDouble()) {
        // QJsonValue can hold integers beyond the exact range of a double.
        const auto integer = value.toInteger();
        if (integer != 0 || value.toDouble() == 0)
            return QString::number(integer);
        const auto real = value.toDouble();
        if (std::isfinite(real)) {
            // Keep whole doubles outside qint64 range parseable as floating-point values.
            const char format = std::trunc(real) == real ? 'e' : 'g';
            return QString::number(real, format, QLocale::FloatingPointShortest);
        }
    }
    fail("Expected a finite KDL scalar");
}

void renderNode(QString &out, const Node &item, int depth)
{
    if (depth > maxDepth)
        fail("Child blocks nested too deeply");
    const QString indent(depth * 4, ' ');
    out += indent + renderTag(item.tag) + ident(item.name);
    for (qsizetype i = 0; i < item.args.size(); ++i)
        out += ' ' + renderTag(item.argTags.value(i)) + renderValue(item.args.at(i));
    for (auto it = item.props.constBegin(); it != item.props.constEnd(); ++it) {
        const auto key = it.key();
        out += ' ' + ident(key) + '=' + renderTag(item.propTags.value(key)) + renderValue(it.value());
    }
    if (!item.children.isEmpty() || item.childrenEnd >= 0) {
        out += " {\n";
        for (const auto &child : item.children)
            renderNode(out, child, depth + 1);
        out += indent + '}';
    }
    out += ";\n";
}
} // namespace

QList<Node> parse(const QString &text)
{
    if (!text.isValidUtf16())
        fail("Invalid Unicode in KDL document");
    return Reader(text).nodes();
}

QString render(const Node &node)
{
    QString result;
    renderNode(result, node, 0);
    if (!result.isValidUtf16())
        fail("Invalid Unicode in KDL node");
    return result;
}

QString splice(QString text, QList<Change> changes)
{
    if (changes.isEmpty())
        return text;
    // Keep the request order for multiple additions at one offset (e.g. new outputs at EOF).
    std::stable_sort(changes.begin(), changes.end(), [](const Change &a, const Change &b) {
        return a.start == b.start ? a.end < b.end : a.start < b.start;
    });
    const QStringView source(text);
    QString result = QStringLiteral("");
    qsizetype cursor = 0;
    for (const auto &change : std::as_const(changes)) {
        if (change.start < cursor || change.end < change.start || change.end > source.size())
            fail("Invalid or overlapping KDL edit");
        if ((change.start < source.size() && source[change.start].isLowSurrogate()) ||
            (change.end < source.size() && source[change.end].isLowSurrogate()))
            fail("KDL edit splits a Unicode character");
        result += source.sliced(cursor, change.start - cursor);
        result += change.value;
        cursor = change.end;
    }
    result += source.sliced(cursor);
    if (!result.isValidUtf16())
        fail("Invalid Unicode in KDL edit");
    return result;
}
} // namespace Clavis::NiriConfig

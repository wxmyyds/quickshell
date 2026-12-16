#include "config.h"

#include <QByteArrayView>
#include <QFile>
#include <QJsonDocument>
#include <QScopeGuard>
#include <QStringList>
#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstring>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>
#include <utility>
#include <xkbcommon/xkbcommon.h>

namespace Clavis::NiriConfig {
namespace {
const Array ipcPrefix{"qs", "-c", "clavis", "ipc", "call"};

Node defaultBindings()
{
    Node section("binds");
    const auto add = [&](const QString &key, const QString &target, const QString &method,
                         const QString &argument = {}) {
        Array args = ipcPrefix;
        args.append(target);
        args.append(method);
        if (!argument.isNull())
            args.append(argument);
        section.children.append(Node(key, {}, {{"repeat", false}}, {Node("spawn", args)}));
    };
    add("Mod+Space", "spotlight", "toggle");
    add("Mod+Slash", "shortcut-map", "toggle");
    add("Mod+BackSpace", "power-menu", "toggle");
    add("Mod+Shift+Space", "spotlight", "web");
    add("Mod+Alt+V", "spotlight", "openMode", "clipboard");
    add("Mod+Alt+W", "spotlight", "openMode", "wallpapers");
    add("Mod+N", "sidebar", "toggle", "dashboard");
    add("Mod+A", "sidebar", "toggle", "quicksettings");
    add("Mod+Ctrl+Comma", "control-center", "toggle", "general");
    add("Mod+Shift+W", "keystone", "hub");
    add("Mod+Shift+T", "keystone", "tools");
    add("Alt+Shift+L", "lock", "open");
    return section;
}

int cursorNumber(const QJsonValue &value, int fallback, int minimum, int maximum)
{
    if (value.isUndefined())
        return fallback;
    bool ok = true;
    const double number = value.isString() ? value.toString().toInt(&ok) : std::trunc(value.toDouble(-1));
    if (!ok || number < minimum || number > maximum)
        fail("Invalid cursor size or inactivity interval");
    return static_cast<int>(number);
}

pid_t socketPeer(const QByteArray &endpoint)
{
    sockaddr_un address{};
    address.sun_family = AF_UNIX;
    if (endpoint.size() >= qsizetype(sizeof(address.sun_path)))
        fail("AF_UNIX path too long");
    std::memcpy(address.sun_path, endpoint.constData(), endpoint.size());
    const int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0)
        fail(QString::fromLocal8Bit(std::strerror(errno)));
    const auto closeSocket = qScopeGuard([fd] { ::close(fd); });
    const timeval timeout{2, 0};
    ucred peer{};
    socklen_t length = sizeof(peer);
    if (::setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout)) < 0 ||
        ::connect(fd, reinterpret_cast<const sockaddr *>(&address), sizeof(address)) < 0 ||
        ::getsockopt(fd, SOL_SOCKET, SO_PEERCRED, &peer, &length) < 0)
        fail(QString::fromLocal8Bit(std::strerror(errno)));
    return peer.pid;
}

QByteArray processData(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        fail(file.errorString());
    const auto data = file.readAll();
    if (file.error() != QFileDevice::NoError)
        fail(file.errorString());
    return data;
}

bool sessionNested()
{
    const auto endpoint = qgetenv("NIRI_SOCKET");
    if (endpoint.isEmpty())
        return false;
    const QString process = "/proc/" + QString::number(socketPeer(endpoint));
    if (processData(process + "/cmdline").split('\0').contains("--headless"))
        return false;
    // Backend selection depends only on these names in the compositor's initial environment.
    const auto environment = processData(process + "/environ");
    for (qsizetype start = 0; start < environment.size();) {
        const auto end = environment.indexOf('\0', start);
        const QByteArrayView entry(environment.constData() + start,
                                   (end < 0 ? environment.size() : end) - start);
        const auto separator = entry.indexOf('=');
        const auto name = separator < 0 ? entry : entry.first(separator);
        if (name == "DISPLAY" || name == "WAYLAND_DISPLAY" || name == "WAYLAND_SOCKET")
            return true;
        if (end < 0)
            break;
        start = end + 1;
    }
    return false;
}

QString modKey(const Graph &graph)
{
    QString mod = "Super", nested;
    for (const auto &entry : graph.ordered) {
        if (entry.second.name != "input")
            continue;
        for (const auto &child : entry.second.children) {
            if (child.args.isEmpty())
                continue;
            if (child.name == "mod-key")
                mod = child.args.first().toString();
            else if (child.name == "mod-key-nested")
                nested = child.args.first().toString();
        }
    }
    if (!sessionNested())
        return mod;
    if (!nested.isEmpty())
        return nested;
    return mod.toLower() == "alt" ? "Super" : "Alt";
}

QString keyIdentity(const QString &key, const QString &mod)
{
    static const QMap<QString, QString> aliases{{"control", "Ctrl"},
                                                {"ctrl", "Ctrl"},
                                                {"win", "Super"},
                                                {"super", "Super"},
                                                {"shift", "Shift"},
                                                {"alt", "Alt"},
                                                {"mod5", "ISO_Level3_Shift"},
                                                {"iso_level3_shift", "ISO_Level3_Shift"},
                                                {"iso_level5_shift", "ISO_Level5_Shift"}};
    static const QStringList buttons{"MouseLeft", "MouseMiddle", "MouseRight", "MouseBack", "MouseForward"};
    auto parts = key.split('+');
    const auto name = parts.takeLast();
    QSet<QString> modifiers;
    for (const auto &part : std::as_const(parts)) {
        const auto alias = part.toLower();
        if (alias == "mod")
            modifiers.insert(mod);
        else if (aliases.contains(alias))
            modifiers.insert(aliases.value(alias));
        else
            fail("Invalid key modifier: " + part);
    }
    QStringList ordered = modifiers.values();
    ordered.sort();
    const auto prefix = ordered.join('+') + ':';
    for (const auto &button : buttons) {
        if (name.compare(button, Qt::CaseInsensitive) == 0)
            return prefix + button;
    }
    const auto encoded = name.toUtf8();
    const bool screenSaver = name.compare("XF86ScreenSaver", Qt::CaseInsensitive) == 0;
    auto symbol = xkb_keysym_from_name(encoded.constData(),
                                       screenSaver ? XKB_KEYSYM_NO_FLAGS : XKB_KEYSYM_CASE_INSENSITIVE);
    if (screenSaver && symbol == XKB_KEY_NoSymbol)
        symbol = xkb_keysym_from_name("XF86ScreenSaver", XKB_KEYSYM_NO_FLAGS);
    if (symbol == XKB_KEY_NoSymbol)
        fail("Unknown XKB key name: " + name);
    return prefix + QString::number(xkb_keysym_to_lower(symbol));
}

bool catalogMethod(const QString &target, const QString &method)
{
    static const auto methods = [] {
        QFile file(":/niri-actions.json");
        if (!file.open(QIODevice::ReadOnly))
            fail(file.errorString());
        const auto document = QJsonDocument::fromJson(file.readAll());
        if (!document.isArray())
            fail("Invalid niri action catalog");
        QSet<QPair<QString, QString>> result;
        for (const auto &entry : document.array()) {
            const auto action = entry.toObject();
            if (action.contains("target") && action.contains("method"))
                result.insert({action.value("target").toString(), action.value("method").toString()});
        }
        return result;
    }();
    return methods.contains({target, method});
}

bool startsWith(const Node &action, const Array &prefix)
{
    if (action.args.size() < prefix.size())
        return false;
    for (qsizetype i = 0; i < prefix.size(); ++i) {
        if (!action.argTags.value(i).isNull() || action.args.at(i) != prefix.at(i))
            return false;
    }
    return true;
}

QString actionIdentity(Node action)
{
    // QJsonObject orders properties by key. Rewrite only the group, never the saved expression.
    if (action.name == "spawn" && action.args.size() >= 5 && startsWith(action, {"key", "ipc", "call"}) &&
        action.argTags.value(3).isNull() && action.argTags.value(4).isNull() &&
        catalogMethod(action.args.at(3).toString(), action.args.at(4).toString())) {
        Array args = ipcPrefix;
        for (qsizetype i = 3; i < action.args.size(); ++i)
            args.append(action.args.at(i));
        action.args = args;
        action.argTags.prepend(QString());
        action.argTags.prepend(QString());
    }
    if (action.name == "spawn" && action.args.size() == 8 && startsWith(action, ipcPrefix) &&
        action.args.at(5) == "sidebar" && action.argTags.value(5).isNull() &&
        action.argTags.value(6).isNull() && action.argTags.value(7).isNull()) {
        const auto method = action.args.at(6).toString();
        if (method == "open" || method == "close" || method == "toggle") {
            if (action.args.at(7) == "left")
                action.args.replace(7, "dashboard");
            else if (action.args.at(7) == "right")
                action.args.replace(7, "quicksettings");
        }
    }
    return render(action).trimmed();
}

// The binding protocol counts Unicode code points; Node and splice use UTF-16 offsets.
class BindingOffsets {
  public:
    explicit BindingOffsets(const QString &text)
    {
        for (qsizetype i = 0; i < text.size(); ++i) {
            if (text.at(i).isLowSurrogate())
                lowSurrogates.append(i);
        }
    }

    qsizetype codePoints(qsizetype offset) const
    {
        const auto end = std::lower_bound(lowSurrogates.cbegin(), lowSurrogates.cend(), offset);
        return offset - (end - lowSurrogates.cbegin());
    }

    qsizetype utf16(qsizetype offset) const
    {
        for (const auto low : lowSurrogates) {
            if (low > offset)
                break;
            ++offset;
        }
        return offset;
    }

  private:
    QList<qsizetype> lowSurrogates;
};

Object bindingProperties(const Node &node)
{
    Object props = node.props;
    for (auto it = node.propTags.cbegin(); it != node.propTags.cend(); ++it) {
        // Tagged properties are read-only. Use the KDL renderer to keep tags and scalar quoting intact.
        Node scalar("v", {props.value(it.key())});
        scalar.argTags.append(it.value());
        props.insert(it.key(), render(scalar).mid(2).chopped(2)); // strip "v " and ";\n"
    }
    return props;
}

bool hasChild(const Node &node, const QString &name)
{
    return std::any_of(node.children.cbegin(), node.children.cend(),
                       [&](const Node &child) { return child.name == name; });
}

QString editOption(const QString &previous, const QString &sectionName, const Node &replacement)
{
    const auto document = parse(previous);
    const Node *section = nullptr, *option = nullptr;
    for (const auto &node : document) {
        if (node.name != sectionName)
            continue;
        section = &node;
        for (const auto &child : node.children) {
            if (child.name == replacement.name)
                option = &child;
        }
    }
    if (option) {
        if (replacement.name == "hot-corners" && hasChild(*option, "off"))
            return previous;
        return splice(previous, {{option->start, option->end, render(replacement).trimmed()}});
    }
    if (section && section->childrenEnd >= 0)
        return splice(previous, {{section->childrenEnd, section->childrenEnd, '\n' + render(replacement)}});
    if (section && sectionName == "animations")
        fail("Animation configuration needs a child block");
    return previous + '\n' + render(Node(sectionName, {}, {}, {replacement}));
}
} // namespace

QString initial(const QString &feature, const Object &request)
{
    const QString header = "// Managed by Clavis.\n";
    if (feature == "hot-corners")
        return editHotCorners(header);
    if (feature == "minimize-animation")
        return request.contains("effect") ? editMinimizeAnimation(header, request) : header;
    if (feature == "outputs")
        return header;
    if (feature == "binds")
        return header + render(defaultBindings());
    if (feature == "layer-rules")
        return header +
               "layer-rule {\n    match namespace=\"^clavis-overview-wallpaper$\";\n"
               "    place-within-backdrop true;\n}\nlayout {\n    background-color \"transparent\";\n}\n";
    if (feature == "effects") {
        if (request.value("xray").toBool(true))
            return header + "// X-Ray is niri's default for client-requested effects.\n";
        return header + "layer-rule {\n    match namespace=\"^clavis-shell-\";\n"
                        "    background-effect { xray false; };\n}\nwindow-rule {\n"
                        "    match title=\"^(clavis-control-center(-[a-z-]+)?|clavis-file-picker)$\";\n"
                        "    background-effect { xray false; };\n}\n";
    }
    const int size = cursorNumber(request.value("size"), 24, 12, 128);
    const int hide = cursorNumber(request.value("hideAfter"), 0, 0, 5000);
    Node cursor("cursor");
    const auto theme = request.value("theme").toString();
    if (!theme.isEmpty())
        cursor.children.append(Node("xcursor-theme", {theme}));
    cursor.children.append(Node("xcursor-size", {size}));
    if (request.value("hideTyping").toBool())
        cursor.children.append(Node("hide-when-typing"));
    if (hide)
        cursor.children.append(Node("hide-after-inactive-ms", {hide}));
    return header + render(cursor);
}

QPair<Array, QString> bindings(const Graph &graph, const QString &managed)
{
    const auto mod = modKey(graph);
    struct Definitions {
        QSet<QString> actions, sections;
        bool duplicate = false;
    };
    QMap<QString, Definitions> definitions;
    QSet<QString> external;
    Array rows;
    for (const auto &[path, section] : graph.ordered) {
        if (section.name != "binds")
            continue;
        const bool owned = path == managed;
        const auto text = graph.files.value(path);
        const BindingOffsets offsets(text);
        const auto sectionId = path + ':' + QString::number(offsets.codePoints(section.start));
        for (const auto &node : section.children) {
            const auto trigger = node.name.section('+', -1).toLower();
            if (trigger.startsWith("wheelscroll") || trigger.startsWith("touchpadscroll") ||
                trigger.startsWith("tabletstylusbutton"))
                continue;
            const auto key = keyIdentity(node.name, mod);
            const auto symbolic = keyIdentity(node.name, "Mod");
            const Node *action = node.children.size() == 1 ? &node.children.first() : nullptr;
            const auto expression = action ? render(*action).trimmed() : QString();
            const auto group = action ? actionIdentity(*action) : QString();
            const bool editable = action && node.tag.isEmpty() && node.args.isEmpty() &&
                                  action->tag.isEmpty() && action->children.isEmpty() &&
                                  node.propTags.isEmpty();
            // Only earlier external definitions with the same symbolic Mod can be overridden.
            if (!owned)
                external.insert(symbolic);
            const auto start = offsets.codePoints(node.start);
            rows.append(Object{{"id", path + ':' + QString::number(start)},
                               {"key", node.name},
                               {"identity", key},
                               {"symbolicIdentity", symbolic},
                               {"action", expression},
                               {"group", group},
                               {"source", path},
                               {"managed", owned},
                               {"props", bindingProperties(node)},
                               {"editable", editable},
                               {"start", qint64(start)},
                               {"end", qint64(offsets.codePoints(node.end))},
                               {"raw", text.mid(node.start, node.end - node.start)},
                               {"override", owned && external.contains(symbolic)},
                               {"section", sectionId}});
            auto &matches = definitions[key];
            matches.actions.insert(group.isEmpty() ? expression : group);
            matches.duplicate |= matches.sections.contains(sectionId);
            matches.sections.insert(sectionId);
        }
    }
    // Collisions concern all disk definitions for the resolved key, not just the effective command.
    for (qsizetype i = 0; i < rows.size(); ++i) {
        auto row = rows.at(i).toObject();
        const auto &matches = definitions[row.value("identity").toString()];
        row.insert("collision", matches.duplicate || matches.actions.size() > 1);
        rows.replace(i, row);
    }
    return {rows, mod};
}

QString editBindings(const Graph &graph, const QString &path, const Object &request)
{
    const auto [rows, mod] = bindings(graph, path);
    const auto id = request.value("id");
    Object selected;
    for (const auto &value : rows) {
        const auto row = value.toObject();
        if (row.value("id") == id) {
            selected = row;
            break;
        }
    }
    if (!id.toString().isEmpty() && selected.isEmpty())
        fail("Binding changed externally; reload before saving");
    const auto text = graph.files.value(path);
    const auto document = parse(text);
    const auto operation = request.value("operation").toString();
    const BindingOffsets offsets(text);
    const auto change = [&](const Object &row, const QString &replacement = {}) {
        const auto start = offsets.utf16(row.value("start").toInteger());
        return Change{start, start + row.value("raw").toString().size(), replacement};
    };
    if (operation == "delete-group") {
        QList<Change> changes;
        QSet<qsizetype> seen;
        for (const auto &value : rows) {
            const auto row = value.toObject();
            if (!row.value("managed").toBool() || row.value("group") != request.value("group"))
                continue;
            const auto deletion = change(row);
            if (!seen.contains(deletion.start)) {
                changes.append(deletion);
                seen.insert(deletion.start);
            }
        }
        if (changes.isEmpty())
            fail("This action has no Clavis bindings to delete");
        return splice(text, changes);
    }
    const bool owned = selected.value("managed").toBool();
    if (operation == "delete") {
        if (!owned)
            fail("Bindings in user configuration cannot be deleted here");
        return splice(text, {change(selected)});
    }
    if (!selected.isEmpty() && !selected.value("editable").toBool())
        fail("This binding is read-only");
    const auto key =
        request.contains("key") ? request.value("key").toString() : selected.value("key").toString();
    if (!selected.isEmpty() && !owned && key != selected.value("key").toString())
        fail("Use + to add another key; the external key remains configured");
    keyIdentity(key, mod);
    const auto action = request.contains("action") ? request.value("action") : selected.value("action");
    const auto actions = parse(action.toString() + '\n');
    if (actions.size() != 1 || !actions.first().children.isEmpty() || !actions.first().tag.isEmpty())
        fail("Enter exactly one niri action expression without a binds wrapper");
    Node node = selected.isEmpty() ? Node(key) : parse(selected.value("raw").toString()).first();
    node.name = key;
    node.children = actions;
    static const QSet<QString> options{"hotkey-overlay-title", "repeat", "allow-when-locked", "cooldown-ms",
                                       "allow-inhibiting"};
    const auto patch = request.value("patch").toObject();
    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it) {
        if (!options.contains(it.key()))
            fail("Unsupported binding option: " + it.key());
        node.props.insert(it.key(), it.value());
    }
    for (const auto &name : request.value("unset").toArray())
        node.props.remove(name.toString());
    if (node.props.contains("allow-when-locked") && actions.first().name != "spawn" &&
        actions.first().name != "spawn-sh")
        fail("Remove allow-when-locked before switching to a non-spawn action");
    const auto value = render(node);
    if (owned)
        return splice(text, {change(selected, value)});
    const Node *section = nullptr;
    for (const auto &item : document) {
        if (item.name != "binds")
            continue;
        if (section)
            fail("Duplicate binds sections; fix the managed file before saving");
        section = &item;
    }
    if (!section)
        return text + "\nbinds {\n" + value + "}\n";
    if (section->childrenEnd < 0)
        fail("The binds section needs a child block");
    return splice(text, {{section->childrenEnd, section->childrenEnd, '\n' + value}});
}

Object minimizeAnimationState(const Graph &graph)
{
    QJsonValue effect("scale");
    bool disabled = false, windowDisabled = false;
    for (const auto &entry : graph.ordered) {
        const auto &node = entry.second;
        if (node.name != "animations")
            continue;
        if (hasChild(node, "off"))
            disabled = true;
        if (hasChild(node, "on"))
            disabled = false;
        for (const auto &child : node.children) {
            if (child.name == "window-minimize-effect" && !child.args.isEmpty())
                effect = child.args.first();
            if (child.name == "window-minimize")
                windowDisabled = hasChild(child, "off");
        }
    }
    return {{"effect", effect}, {"disabled", disabled || windowDisabled}};
}

QString editMinimizeAnimation(const QString &previous, const Object &request)
{
    const auto effect = request.contains("effect") ? request.value("effect").toString() : QString("scale");
    if (effect != "scale" && effect != "genie")
        fail("Unknown window animation effect");
    return editOption(previous, "animations", Node("window-minimize-effect", {effect}));
}

Object hotCornersState(const Graph &graph)
{
    bool globalDisabled = false;
    QString globalSource;
    Array conflicts;
    QSet<QString> seen;
    for (const auto &[path, node] : graph.ordered) {
        if (node.name == "gestures") {
            for (const auto &child : node.children) {
                if (child.name == "hot-corners") {
                    globalDisabled = hasChild(child, "off");
                    globalSource = path;
                }
            }
        } else if (node.name == "output" && !node.args.isEmpty() && node.args.first().isString() &&
                   node.argTags.value(0).isNull()) {
            // Only the first matching output applies. Even an empty hot-corners block replaces the global
            // one.
            const auto identifier = node.args.first().toString();
            const auto lower = identifier.toLower();
            if (seen.contains(lower))
                continue;
            seen.insert(lower);
            for (const auto &child : node.children) {
                if (child.name == "hot-corners" && !hasChild(child, "off")) {
                    conflicts.append(Object{{"identifier", identifier}, {"source", path}});
                    break;
                }
            }
        }
    }
    return {{"disabled", globalDisabled && conflicts.isEmpty()},
            {"globalDisabled", globalDisabled},
            {"globalSource", globalSource},
            {"outputConflicts", conflicts}};
}

QString hotCornersConflictMessage(const Object &state)
{
    QStringList outputs;
    for (const auto &value : state.value("outputConflicts").toArray()) {
        const auto row = value.toObject();
        outputs.append(row.value("identifier").toString() + " (" + row.value("source").toString() + ')');
    }
    if (!outputs.isEmpty())
        return "Disable native hot corners in these output blocks before setting up Clavis: " +
               outputs.join(", ");
    return "Another configuration enables native hot corners; move the Clavis hot-corners include after "
           "it: " +
           state.value("globalSource").toString();
}

QString editHotCorners(const QString &previous)
{
    return editOption(previous, "gestures", Node("hot-corners", {}, {}, {Node("off")}));
}
} // namespace Clavis::NiriConfig

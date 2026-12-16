#include "config.h"

#include <QStringList>
#include <QVariant>
#include <cmath>

namespace Clavis::NiriConfig {

QString identity(const Object &output)
{
    QStringList parts;
    for (const auto *key : {"make", "model", "serial"}) {
        const auto value = output.value(key);
        QString part = value.toString();
        if (value.isDouble() && value.toDouble() != 0)
            part = value.toVariant().toString();
        parts.append(part.isEmpty() ? QString("Unknown") : part);
    }
    return parts.join(' ');
}

bool matches(const QString &name, const Object &output)
{
    const auto lower = name.toLower();
    return lower == output.value("name").toString().toLower() || lower == identity(output).toLower();
}

namespace {
const QStringList basicKeys = {
    "off",        "mode", "scale", "transform", "position", "variable-refresh-rate", "focus-at-startup",
    "hot-corners"};
const QStringList layoutKeys = {"gaps", "default-column-width", "preset-column-widths",
                                "always-center-single-column"};
const QStringList corners = {"off", "top-left", "top-right", "bottom-left", "bottom-right"};
const QStringList transforms = {"normal",  "90",         "180",         "270",
                                "flipped", "flipped-90", "flipped-180", "flipped-270"};

struct Output {
    const Node *node;
    QString source;
    bool managed;
    bool editable;
    Object settings;
};

bool bare(const Node &node) { return node.args.isEmpty() && node.props.isEmpty() && node.children.isEmpty(); }

void inspectLayout(const Node &layout, Output &output)
{
    if (!layout.args.isEmpty() || !layout.props.isEmpty())
        output.editable = false;
    QSet<QString> seen;
    for (const auto &option : layout.children) {
        const auto &key = option.name;
        if (!layoutKeys.contains(key))
            continue;
        if (seen.contains(key) || !option.tag.isEmpty() || !option.props.isEmpty())
            output.editable = false;
        seen.insert(key);
        if (key == "gaps" || key == "always-center-single-column") {
            output.settings.insert(key, option.args.isEmpty() ? QJsonValue(true) : option.args.first());
            continue;
        }
        Array widths;
        for (const auto &width : option.children) {
            if ((width.name != "proportion" && width.name != "fixed") || width.args.size() != 1 ||
                !width.children.isEmpty() || !width.props.isEmpty() || !width.tag.isEmpty()) {
                output.editable = false;
                continue;
            }
            widths.append(Object{{"kind", width.name}, {"value", width.args.first()}});
        }
        output.settings.insert(key, widths);
    }
}

void inspectSettings(Output &output)
{
    auto &settings = output.settings;
    QSet<QString> seen;
    for (const auto &child : output.node->children) {
        const auto &name = child.name;
        // A modeline takes precedence over mode, so editing the latter would be misleading.
        if (name == "modeline")
            output.editable = false;
        if (!basicKeys.contains(name) && name != "layout")
            continue;
        if (seen.contains(name) || !child.tag.isEmpty())
            output.editable = false;
        seen.insert(name);
        if (name == "off" || name == "focus-at-startup") {
            if (!bare(child))
                output.editable = false;
            if (name == "off")
                settings.insert("enabled", false);
            else
                settings.insert("focusAtStartup", true);
        } else if (name == "mode" || name == "scale" || name == "transform") {
            if (child.args.size() == 1 && child.props.isEmpty() && child.children.isEmpty())
                settings.insert(name, child.args.first());
            else
                output.editable = false;
        } else if (name == "position") {
            if (child.props.size() == 2 && child.props.contains("x") && child.props.contains("y") &&
                child.args.isEmpty() && child.children.isEmpty())
                settings.insert(name, child.props);
            else
                output.editable = false;
        } else if (name == "variable-refresh-rate") {
            const auto demand = child.props.value("on-demand");
            if (!child.args.isEmpty() || !child.children.isEmpty() ||
                (!child.props.isEmpty() && (child.props.size() != 1 || !demand.isBool())))
                output.editable = false;
            settings.insert("vrr", demand.toBool() ? "on-demand" : "on");
        } else if (name == "hot-corners") {
            if (!child.args.isEmpty() || !child.props.isEmpty())
                output.editable = false;
            Array names;
            for (const auto &corner : child.children) {
                if (!bare(corner) || !corner.tag.isEmpty() || !corners.contains(corner.name))
                    output.editable = false;
                names.append(corner.name);
            }
            settings.insert("hotCorners", names);
        } else if (name == "layout") {
            inspectLayout(child, output);
        }
    }
}

QList<Output> collectOutputs(const Graph &graph, const QString &path)
{
    QList<Output> rows;
    for (const auto &[source, node] : graph.ordered) {
        if (node.name != "output")
            continue;
        if (node.args.size() != 1 || !node.args.first().isString() || !node.argTags.value(0).isEmpty())
            fail("Invalid output identifier");
        Output row{&node, source, source == path, node.tag.isEmpty() && node.props.isEmpty(), {}};
        inspectSettings(row);
        rows.append(row);
    }
    return rows;
}

bool present(const QJsonValue &value) { return !value.isUndefined() && !value.isNull(); }

double number(const QJsonValue &value, double low, double high)
{
    const double result = value.toDouble();
    if (!value.isDouble() || !std::isfinite(result) || result < low || result > high)
        fail("Output value is outside its allowed range");
    return result;
}

Node encodeCorners(const QJsonValue &value)
{
    const auto names = value.toArray();
    if (names.isEmpty() || names.size() > corners.size())
        fail("Invalid hot corners override");
    Node result("hot-corners");
    QSet<QString> seen;
    for (const auto &item : names) {
        const auto name = item.toString();
        if (!corners.contains(name) || seen.contains(name) || (name == "off" && names.size() > 1))
            fail("Invalid hot corners override");
        seen.insert(name);
        result.children.append(Node(name));
    }
    return result;
}

QList<Node> encodeBasic(const Object &settings)
{
    QList<Node> nodes;
    if (!settings.value("enabled").toBool(true))
        nodes.append(Node("off"));
    if (const auto mode = settings.value("mode"); present(mode)) {
        if (!mode.isString() || mode.toString().toUcs4().size() > 100)
            fail("Invalid output mode");
        nodes.append(Node("mode", {mode}));
    }
    if (const auto scale = settings.value("scale"); present(scale))
        nodes.append(Node("scale", {number(scale, 0.1, 10)}));
    if (const auto transform = settings.value("transform"); present(transform)) {
        if (!transforms.contains(transform.toString()))
            fail("Invalid output transform");
        nodes.append(Node("transform", {transform}));
    }
    if (const auto position = settings.value("position"); present(position)) {
        Object props;
        for (const auto *axis : {"x", "y"})
            props.insert(
                axis, static_cast<int>(number(position.toObject().value(axis), -2147483648.0, 2147483647)));
        nodes.append(Node("position", {}, props));
    }
    const auto vrr = settings.value("vrr");
    if (!vrr.isUndefined() && vrr.toString() != "off") {
        if (vrr.toString() != "on" && vrr.toString() != "on-demand")
            fail("Invalid VRR policy");
        nodes.append(Node("variable-refresh-rate", {}, {{"on-demand", vrr.toString() == "on-demand"}}));
    }
    if (settings.value("focusAtStartup").toBool())
        nodes.append(Node("focus-at-startup"));
    if (const auto value = settings.value("hotCorners"); present(value))
        nodes.append(encodeCorners(value));
    return nodes;
}

QList<Node> encodeLayout(const Object &settings)
{
    QList<Node> nodes;
    for (const auto &key : layoutKeys) {
        const auto value = settings.value(key);
        if (!present(value))
            continue;
        if (key == "gaps") {
            nodes.append(Node(key, {number(value, 0, 65535)}));
        } else if (key == "always-center-single-column") {
            if (!value.isBool())
                fail("Invalid boolean override");
            nodes.append(Node(key, {value}));
        } else {
            const auto widths = value.toArray();
            if (!value.isArray() || widths.size() > (key == "default-column-width" ? 1 : 32))
                fail("Invalid column widths");
            Node option(key);
            for (const auto &item : widths) {
                const auto width = item.toObject();
                const auto kind = width.value("kind").toString();
                const bool fixed = kind == "fixed";
                if (!fixed && kind != "proportion")
                    fail("Invalid column width type");
                const double size = number(width.value("value"), fixed ? 1 : 0.01, fixed ? 65535 : 100);
                if (fixed && std::trunc(size) != size)
                    fail("Fixed widths must be whole pixels");
                option.children.append(
                    Node(kind, {fixed ? QJsonValue(static_cast<int>(size)) : QJsonValue(size)}));
            }
            nodes.append(option);
        }
    }
    return nodes;
}

const Node *selectOutput(const QList<Output> &rows, const QString &identifier, const Object &live)
{
    const auto lower = identifier.toLower();
    const Output *selected = nullptr;
    int liveMatches = 0;
    bool external = false;
    for (const auto &row : rows) {
        const auto name = row.node->args.first().toString();
        const bool exact = name.toLower() == lower;
        if (exact) {
            if (selected)
                fail("Duplicate output blocks; resolve the conflict before editing");
            selected = &row;
        }
        const bool alias = !live.isEmpty() && matches(name, live);
        if (alias)
            ++liveMatches;
        if (!row.managed && (exact || alias))
            external = true;
    }
    if (liveMatches > 1)
        fail("Multiple output blocks match this display; resolve the conflict before editing");
    if (external)
        fail("Output is configured in another file; edit that file to resolve the conflict");
    if (selected && !selected->editable)
        fail("This output contains unsupported syntax; edit it manually");
    return selected ? selected->node : nullptr;
}

// Keep all offsets relative to the original document, including nested layout edits.
void replaceChildren(QList<Change> &changes, const Node &parent, const QStringList &keys,
                     const QList<Node> &nodes)
{
    if (parent.childrenEnd < 0)
        fail(parent.name == "layout" ? "Layout override needs a child block"
                                     : "Output configuration needs a child block");
    for (const auto &child : parent.children) {
        if (keys.contains(child.name))
            changes.append(Change{child.start, child.end, {}});
    }
    QString replacement = "\n";
    for (const auto &node : nodes)
        replacement += render(node);
    changes.append(Change{parent.childrenEnd, parent.childrenEnd, replacement});
}
} // namespace

Array inspectOutputs(const Graph &graph, const QString &path)
{
    Array result;
    const auto rows = collectOutputs(graph, path);
    for (const auto &row : rows) {
        const auto &node = *row.node;
        result.append(Object{{"identifier", node.args.first()},
                             {"source", row.source},
                             {"managed", row.managed},
                             {"settings", row.settings},
                             {"editable", row.editable},
                             {"start", qint64(node.start)},
                             {"end", qint64(node.end)}});
    }
    return result;
}

QString editOutputs(const Graph &graph, const QString &path, const Object &request)
{
    const auto text = graph.files.value(path);
    const auto rows = collectOutputs(graph, path);
    const auto outputs = request.value("outputs");
    const auto patches = outputs.toArray();
    if ((!outputs.isUndefined() && !outputs.isArray()) || patches.size() > 64)
        fail("Invalid output configuration");
    QSet<QString> identifiers;
    for (const auto &value : patches) {
        const auto identifier = value.toObject().value("identifier").toString();
        if (identifier.isEmpty() || identifier.toUcs4().size() > 512)
            fail("Invalid output identifier");
        const auto lower = identifier.toLower();
        if (identifiers.contains(lower))
            fail("Duplicate output identifiers");
        identifiers.insert(lower);
    }

    QList<Change> changes;
    for (const auto &value : patches) {
        const auto patch = value.toObject();
        const auto identifier = patch.value("identifier").toString();
        const auto *selected = selectOutput(rows, identifier, patch.value("identity").toObject());
        if (patch.value("delete").toBool()) {
            if (selected)
                changes.append(Change{selected->start, selected->end, {}});
            continue;
        }
        if (!patch.value("settings").isObject())
            fail("Invalid output configuration");
        const auto settings = patch.value("settings").toObject();
        auto basic = encodeBasic(settings);
        const auto layout = encodeLayout(settings);
        const Node *section = nullptr;
        if (selected) {
            for (const auto &child : selected->children) {
                if (child.name == "layout") {
                    section = &child;
                    break;
                }
            }
        }
        if (section)
            replaceChildren(changes, *section, layoutKeys, layout);
        else if (!layout.isEmpty())
            basic.append(Node("layout", {}, {}, layout));
        if (selected)
            replaceChildren(changes, *selected, basicKeys, basic);
        else
            changes.append(
                Change{text.size(), text.size(), "\n" + render(Node("output", {identifier}, {}, basic))});
    }
    return splice(text, changes);
}

} // namespace Clavis::NiriConfig

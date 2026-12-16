#include "config.h"

#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <algorithm>

namespace Clavis::NiriConfig {
QString fragmentPath(const QString &main, const QString &feature)
{
    return QFileInfo(main).absolutePath() + "/clavis/" + feature + ".kdl";
}

namespace {
Object keymapOptions(const Node &input)
{
    Object options;
    for (const auto &keyboard : input.children) {
        if (keyboard.name != "keyboard")
            continue;
        for (const auto &xkb : keyboard.children) {
            if (xkb.name != "xkb")
                continue;
            for (const auto &option : xkb.children) {
                static const QSet<QString> keys{"rules", "model", "layout", "variant", "options", "file"};
                if (!option.args.isEmpty() && keys.contains(option.name))
                    options.insert(option.name, option.args.first());
            }
        }
    }
    return options;
}

void inspectLayout(const Graph &graph, Object &state, QSet<QString> &files)
{
    Object keymap;
    bool transparent = false, backdrop = false;
    for (const auto &item : graph.ordered) {
        const auto &node = item.second;
        if (node.name == "input") {
            const auto options = keymapOptions(node);
            for (auto it = options.begin(); it != options.end(); ++it)
                keymap.insert(it.key(), it.value());
        } else if (node.name == "layout") {
            for (const auto &child : node.children) {
                if (child.name == "background-color")
                    transparent = child.args == Array{"transparent"} || child.args == Array{"#00000000"};
            }
        } else if (node.name == "layer-rule") {
            bool matches = false, excluded = false;
            for (const auto &child : node.children) {
                matches |= child.name == "match" &&
                           child.props == Object{{"namespace", "^clavis-overview-wallpaper$"}};
                excluded |= child.name == "exclude";
            }
            if (matches && !excluded) {
                for (const auto &child : node.children) {
                    if (child.name == "place-within-backdrop")
                        backdrop = child.args == Array{true};
                }
            }
        }
    }
    auto path = keymap.value("file").toString();
    if (path.startsWith("~/"))
        path = QDir::homePath() + path.mid(1);
    if (QDir::isAbsolutePath(path))
        files.insert(path);
    state.insert("keymap", keymap);
    state.insert("overviewSatisfied", transparent && backdrop);
    state.insert("overviewTransparent", transparent);
    state.insert("overviewBackdrop", backdrop);
}

void inspect(const Graph &graph, const QString &program, Object &state, Object &fragments,
             Object &diagnostics, QSet<QString> &files)
{
    for (auto it = graph.targets.cbegin(); it != graph.targets.cend(); ++it) {
        files.insert(it.key());
        files.insert(it.value());
    }
    if (!graph.error.isEmpty())
        fail(graph.error);
    state.insert("revision", graph.revision());
    state.insert("minimizeAnimation", minimizeAnimationState(graph));
    const auto corners = hotCornersState(graph);
    state.insert("hotCorners", corners);
    state.insert("outputs", inspectOutputs(graph, pathKey(fragmentPath(graph.main, "outputs"))));
    const auto managed = fragmentPath(graph.main, "binds");
    const auto [rows, mod] = bindings(graph, pathKey(managed));
    state.insert("bindings", rows);
    state.insert("modKey", mod);
    for (const auto &value : rows) {
        if (value.toObject().value("collision").toBool()) {
            diagnostics.insert("conflicts", true);
            break;
        }
    }
    try {
        safeTarget(managed, true);
    } catch (const std::exception &) {
        diagnostics.insert("writable", false);
    }
    for (const auto &feature : features) {
        const auto path = pathKey(fragmentPath(graph.main, feature));
        const auto phase = !graph.references.contains(path) ? "not-connected"
                           : graph.missing.contains(path)   ? "missing"
                                                            : "ready";
        fragments.insert(feature, Object{{"path", path}, {"state", phase}});
    }
    inspectLayout(graph, state, files);
    auto hot = fragments.value("hot-corners").toObject();
    const bool ready = hot.value("state") == "ready";
    if (graph.missing.isEmpty() || ready) {
        try {
            graph.validate(program);
        } catch (const Rejected &error) {
            diagnostics.insert("invalid", true);
            diagnostics.insert("details", QString::fromUtf8(error.what()));
        }
    }
    if (ready && diagnostics.value("invalid").toBool()) {
        hot.insert("state", "error");
        hot.insert("details", diagnostics.value("details"));
    } else if (ready && !corners.value("disabled").toBool()) {
        hot.insert("state", "conflict");
        hot.insert("details", hotCornersConflictMessage(corners));
    }
    fragments.insert("hot-corners", hot);
}

Object catalog(const QString &program)
{
    const auto document = QJsonDocument::fromJson(readText(":/niri-actions.json").toUtf8());
    if (!document.isArray())
        fail("Invalid niri action catalog");
    QTemporaryDir directory;
    if (!directory.isValid())
        fail(directory.errorString());
    const auto path = directory.filePath("config.kdl");
    Array entries;
    for (const auto &value : document.array()) {
        auto action = value.toObject();
        action.insert("supported", true);
        if (action.value("category") != "clavis") {
            replaceFile(path, "binds { F24 { " + action.value("expression").toString() + "; }; }\n");
            try {
                invokeNiri(program, {"validate", "-c", path}, 20000);
                action.insert("error", "");
            } catch (const Rejected &error) {
                action.insert("supported", false);
                action.insert("error", QString::fromUtf8(error.what()));
            }
        }
        entries.append(action);
    }
    return {{"schemaVersion", 1}, {"catalog", entries}};
}
} // namespace

Object status(const Object &request)
{
    const auto main = mainPath(request);
    const auto program = request.value("niri").toString("niri");
    Object state{
        {"schemaVersion", 1}, {"main", main}, {"bindings", Array{}}, {"revision", ""}, {"error", ""}};
    Object diagnostics{{"conflicts", false}, {"invalid", false}, {"writable", true}, {"details", ""}};
    Object fragments;
    QSet<QString> files{main}, repair;
    for (const auto &feature : features)
        files.insert(fragmentPath(main, feature));
    try {
        for (const auto &feature : features)
            repair.insert(pathKey(fragmentPath(main, feature)));
        const Graph graph(main, repair, {}, true);
        inspect(graph, program, state, fragments, diagnostics, files);
    } catch (const std::exception &error) {
        state.insert("error", QString::fromUtf8(error.what()));
        for (const auto &feature : features)
            fragments.insert(feature, Object{{"path", fragmentPath(main, feature)}, {"state", "error"}});
    }
    int version = 0;
    try {
        const auto output = invokeNiri(program, {"--version"}, 5000);
        const auto match = QRegularExpression(R"(\b(\d+)\.(\d+))").match(output);
        if (!match.hasMatch())
            fail("Unable to determine the niri version");
        version = match.captured(1).toInt() * 100 + match.captured(2).toInt();
        state.insert("niriVersion", output);
    } catch (const std::exception &error) {
        state.insert("error", QString::fromUtf8(error.what()));
    }
    for (const auto &feature : features) {
        if (version < (feature == "effects" ? 2604 : 2511)) {
            auto object = fragments.value(feature).toObject();
            object.insert("state", "unsupported");
            fragments.insert(feature, object);
        }
    }
    auto paths = files.values();
    std::sort(paths.begin(), paths.end());
    state.insert("files", Array::fromStringList(paths));
    state.insert("diagnostics", diagnostics);
    state.insert("fragments", fragments);
    return state;
}

Object run(const Object &request)
{
    const auto operation = request.value("operation");
    if (operation.isUndefined() || operation == "status")
        return status(request);
    if (operation == "catalog")
        return catalog(request.value("niri").toString("niri"));
    return mutate(request);
}
} // namespace Clavis::NiriConfig

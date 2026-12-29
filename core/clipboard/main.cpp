#include "clipboard.h"
#include "niri_ipc_client.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QDir>
#include <QEventLoop>
#include <QFile>
#include <QJsonArray>
#include <QStandardPaths>
#include <QScopeGuard>
#include <fcntl.h>
#include <sys/file.h>
#include <QJsonDocument>
#include <QRegularExpression>
#include <cstdio>
#include <sys/stat.h>
#include <unistd.h>

namespace Clipboard {
Result fail(ExitCode status, const QString &code, const QString &message, QJsonObject fields)
{
    fields["error"] = QJsonObject{{"code", code}, {"message", message}};
    return {status, fields, "Error [" + code + "]: " + message};
}

namespace {
bool validId(const QString &id)
{
    static const QRegularExpression pattern(R"(\A0*[1-9][0-9]*\z)");
    return pattern.match(id).hasMatch();
}

Result overview(const Tools &tools, bool listing, int limit)
{
    auto fields = tools.common();
    bool history = !tools.history.isEmpty();
    const bool restore = history && !tools.copy.isEmpty();
    const bool watching = (!listing || history) && watcherRunning();
    fields["canList"] = history;
    fields["canRestore"] = restore;
    fields["watcherRunning"] = watching;
    fields["available"] = restore && (listing || watching);
    if (!listing && !restore)
        return fail(Dependency, "clipboard_dependency_unavailable", "cliphist and wl-copy are required",
                    fields);
    QJsonArray rows;
    if (listing) {
        fields["entries"] = rows;
        if (!history)
            return fail(Dependency, "cliphist_unavailable", "cliphist is not installed", fields);
        const auto result = run(tools.history, {"list"});
        if (!result.ok) {
            fields["available"] = false;
            fields["canList"] = false;
            return fail(Failure, "cliphist_list_failed", "unable to read clipboard history", fields);
        }
        QByteArrayView data(result.bytes);
        while (!data.isEmpty() && rows.size() < limit) {
            auto end = data.indexOf('\n');
            auto line = end < 0 ? data : data.first(end);
            data = end < 0 ? QByteArrayView() : data.sliced(end + 1);
            if (line.endsWith('\r'))
                line.chop(1);
            const auto tab = line.indexOf('\t');
            if (tab <= 0)
                continue;
            const auto id = QString::fromLatin1(line.first(tab));
            if (validId(id))
                rows.append(summary(id, QString::fromUtf8(line.sliced(tab + 1))));
        }
        fields["entries"] = rows;
    }
    if (rows.isEmpty() && !watching)
        return fail(Dependency, "cliphist_watcher_inactive", "cliphist watcher is inactive", fields);
    return {Success, fields, listing ? QString::number(rows.size()) + " clipboard entries" : "available"};
}

Result action(const QString &name, const QString &id)
{
    Tools tools;
    QJsonObject deps{{"dependencies", tools.dependencies()}};
    if (tools.history.isEmpty())
        return fail(Dependency, "cliphist_unavailable", "cliphist is not installed", deps);
    auto fields = tools.common();
    fields["available"] = true;
    if (name != "clear") {
        if (!validId(id))
            return fail(Usage, "usage_error", "clipboard entry id must be a positive decimal integer");
        fields["id"] = id;
        deps["id"] = id;
    }
    // Do not let an in-flight inspect recreate private previews after delete
    // or wipe. Use the directory inode (not the watcher lock) for serialization.
    int cacheFd = -1;
    const auto closeCache = qScopeGuard([&] {
        if (cacheFd >= 0)
            ::close(cacheFd);
    });
    if (name != "restore") {
        const auto cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/clavis";
        if (!QDir().mkpath(cache))
            return fail(Failure, "clipboard_preview_failed", "unable to access preview cache", fields);
        cacheFd = ::open(QFile::encodeName(cache).constData(), O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (cacheFd < 0 || ::flock(cacheFd, name == "inspect" ? LOCK_SH : LOCK_EX) != 0)
            return fail(Failure, "clipboard_preview_failed", "unable to lock preview cache", fields);
    }
    if (name == "clear" || name == "delete") {
        const bool clear = name == "clear";
        if (!run(tools.history, {clear ? "wipe" : "delete"}, id.toLatin1()).ok)
            return clear
                       ? fail(Failure, "cliphist_clear_failed", "unable to clear clipboard history", fields)
                       : fail(Failure, "cliphist_delete_failed", "unable to delete clipboard entry", fields);
        if (!removePreviews(id))
            return fail(Failure, "clipboard_preview_failed",
                        "history updated but cached previews could not be removed", fields);
        return {Success, fields, clear ? "Clipboard history cleared" : "Clipboard entry deleted"};
    }
    const bool restoring = name == "restore";
    if (restoring && tools.copy.isEmpty())
        return fail(Dependency, "wl_copy_unavailable", "wl-copy is not installed", deps);
    const auto result = run(tools.history, {"decode"}, id.toLatin1());
    if (result.oversized)
        return fail(Failure, "clipboard_payload_too_large", "clipboard payload exceeds the safe limit",
                    fields);
    if (!result.ok)
        return fail(Failure, restoring ? "cliphist_decode_failed" : "clipboard_inspect_failed",
                    "unable to decode clipboard entry", deps);
    auto payload = inspect(id, result.bytes, restoring, fields);
    if (!restoring || payload.status != Success)
        return payload;
    fields["payloadKind"] = payload.fields.value("payloadKind");
    fields["mimeType"] = payload.fields.value("mimeType");
    if (!publish(tools.copy, fields.value("mimeType").toString(), result.bytes))
        return fail(Failure, "wl_copy_failed", "unable to write clipboard entry", fields);
    return {Success, fields, "Clipboard entry restored"};
}

Result pickColor(const Tools &tools)
{
    if (tools.copy.isEmpty())
        return fail(Dependency, "wl_copy_unavailable", "wl-copy is not installed");
    if (qEnvironmentVariableIsEmpty("NIRI_SOCKET"))
        return fail(Failure, "color_pick_failed", "NIRI_SOCKET is not set");

    QEventLoop loop;
    QJsonValue reply;
    QString error;
    NiriIpcClient client;
    client.requestAsync(
        QStringLiteral("PickColor"), &loop,
        [&](const QJsonValue &value, const QString &reason) {
            reply = value;
            error = reason;
            // A connection failure can arrive before exec() starts.
            QMetaObject::invokeMethod(&loop, &QEventLoop::quit, Qt::QueuedConnection);
        },
        30000);
    loop.exec();
    if (!error.isEmpty())
        return fail(Failure, "color_pick_failed", error);

    const auto picked = reply.toObject().value("PickedColor");
    if (picked.isNull())
        return {Success, {{"copied", false}}, "Color picking cancelled"};
    const auto rgb = picked.toObject().value("rgb").toArray();
    const auto invalid = [] {
        return fail(Failure, "invalid_picked_color", "Niri returned an invalid color");
    };
    if (rgb.size() != 3)
        return invalid();
    QByteArray bytes;
    for (const auto &channel : rgb) {
        const double value = channel.toDouble(-1);
        if (!(value >= 0 && value <= 1))
            return invalid();
        bytes.append(static_cast<char>(qRound(value * 255)));
    }
    if (!publish(tools.copy, "text/plain;charset=utf-8", "#" + bytes.toHex().toUpper()))
        return fail(Failure, "wl_copy_failed", "unable to copy picked color");
    return {Success, {{"copied", true}}, "Color copied to clipboard"};
}

Result dispatch(const QStringList &argv, QString &command)
{
    const QString name = argv.value(1);
    const bool hasId = name == "restore" || name == "inspect" || name == "delete";
    const bool known = hasId || name == "list" || name == "status" || name == "config" || name == "clear" ||
                       name == "store" || name == "watch" || name == "pick-color";
    command = known ? "clipboard." + name : "clipboard";
    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addPositionalArgument(
        "command", "list, inspect, restore, delete, clear, status, watch, store, config or pick-color");
    if (hasId)
        parser.addPositionalArgument("id", "Positive decimal history ID");
    parser.addOption({"json", "Output JSON"});
    parser.addOption({"format", "Output format (json)", "format"});
    if (name == "config")
        parser.addOption({"max-items", "Set history limit (50-750, step 50)", "count"});
    if (name == "list")
        parser.addOption({"limit", "Maximum entries to list (1-750)", "count", "100"});
    if (name == "store")
        parser.addOption({"stdin", "Use watcher input"});
    const bool parsed = parser.parse(argv);
    if (parsed && parser.isSet("help"))
        parser.showHelp();
    if (!known || !parsed || parser.positionalArguments().size() != (hasId ? 2 : 1) ||
        (parser.isSet("format") && parser.value("format") != "json"))
        return fail(Usage, "usage_error", "invalid clipboard command arguments");
    if (name == "config")
        return config(parser.isSet("max-items") ? QStringLiteral("") + parser.value("max-items") : QString());
    if (name == "store")
        return store(Tools(), parser.isSet("stdin"));
    if (name == "watch")
        return watch(Tools());
    if (name == "pick-color")
        return pickColor(Tools());
    if (name == "status")
        return overview(Tools(), false, 0);
    if (name == "list") {
        bool ok = false;
        int limit = parser.value("limit").toInt(&ok);
        if (!ok)
            return fail(Usage, "usage_error", "limit must be an integer");
        return overview(Tools(), true, qBound(1, limit, MaxItems));
    }
    return action(name, parser.positionalArguments().value(1));
}
} // namespace
} // namespace Clipboard

int main(int argc, char **argv)
{
    ::umask(0077);
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    QString command;
    auto result = Clipboard::dispatch(args, command);
    if (args.contains("--json") || args.contains("--format") || args.contains("--format=json")) {
        auto &fields = result.fields;
        fields["schemaVersion"] = 1;
        fields["command"] = command;
        fields["ok"] = result.status == Clipboard::Success;
        if (!fields.contains("error"))
            fields["error"] = QJsonValue::Null;
        const auto json = QJsonDocument(fields).toJson(QJsonDocument::Compact);
        std::fprintf(stdout, "%s\n", json.constData());
    } else
        std::fprintf(result.status == Clipboard::Success ? stdout : stderr, "%s\n",
                     qPrintable(result.message));
    return result.status;
}

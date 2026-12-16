#include "clavis_release.h"
#include "desktop_files.h"
#include <QCoreApplication>
#include <QDir>
#include <QEventLoop>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTextStream>
#include <cerrno>
#include <cstring>
#include <unistd.h>
#include <vector>

namespace {
using Object = QJsonObject;
using Array = QJsonArray;

int reply(const QString &command, Object data, int code = 0)
{
    data.insert("schemaVersion", 1);
    data.insert("command", command);
    data.insert("ok", !code);
    if (!data.contains("error"))
        data.insert("error", QJsonValue::Null);
    const auto line = QJsonDocument(data).toJson(QJsonDocument::Compact) + '\n';
    return fwrite(line.constData(), 1, line.size(), stdout) == size_t(line.size()) ? code : 1;
}

int error(const QString &command, const QString &reason, const QString &message, int code = 2)
{
    return reply(command, {{"error", Object{{"code", reason}, {"message", message}}}}, code);
}

QString sibling(const QString &program) { return QCoreApplication::applicationDirPath() + '/' + program; }

int execute(const QString &command, const QString &program, const QStringList &arguments)
{
    // Replace the dispatcher so signals, stdin, streaming output and exit status belong to the backend.
    QList<QByteArray> encoded{QFile::encodeName(program)};
    for (const auto &arg : arguments)
        encoded.append(arg.toLocal8Bit());
    std::vector<char *> argv;
    for (auto &arg : encoded)
        argv.push_back(arg.data());
    argv.push_back(nullptr);
    execvp(argv.front(), argv.data());
    const auto cause = QString::fromLocal8Bit(strerror(errno));
    return error(command, "command_unavailable", program + ": " + cause, 3);
}

int quickshell(const QString &command, QStringList args)
{
    QStringList invocation{"-c", "clavis"};
    if (command == "ipc") {
        invocation.append("ipc");
        if (args.isEmpty() || args == QStringList{"show"} || args == QStringList{"list"})
            invocation.append("show");
        else if (args.size() >= 3 && args.first() == "call")
            invocation.append(args);
        else
            return error(command, "usage_error", "ipc call TARGET METHOD [ARGUMENTS...] | show");
    } else {
        QString mode, rules;
        bool daemon = false;
        while (!args.isEmpty()) {
            const auto arg = args.takeFirst();
            if (arg == "--foreground" || arg == "--no-duplicate")
                continue;
            if (arg == "-d" || arg == "--daemon")
                daemon = true;
            else if (arg == "--log-rules" && !args.isEmpty())
                rules = args.takeFirst();
            else if (arg.startsWith("--log-rules="))
                rules = arg.mid(12);
            else if (arg == "--show" || arg == "-s")
                mode = "show";
            else if (arg == "--kill" || arg == "-k")
                mode = "kill";
            else if (arg == "--log" || arg == "-l")
                mode = "log";
            else
                return error(command, "usage_error", "Invalid shell argument: " + arg);
        }
        if (mode == "show")
            invocation << "ipc" << "show";
        else if (mode == "kill")
            invocation << "kill";
        else {
            invocation << (mode == "log" ? "log" : "-n");
            if (daemon && mode.isEmpty())
                invocation << "-d";
            if (!rules.isEmpty())
                invocation << (mode == "log" ? "-r" : "--log-rules") << rules;
        }
    }
    return execute(command, "qs", invocation);
}

Object fileStatus(DesktopFiles &files)
{
    auto status = Object::fromVariantMap(files.fileStatus());
    const bool fd = status.value("canSearch").toBool();
    status.insert("available", fd);
    status.insert("capabilities", Object{{"search", true}, {"open", true}, {"reveal", true}});
    status.insert("dependencies", Object{{"fd", fd},
                                         {"gio", true},
                                         {"xdgOpen", !QStandardPaths::findExecutable("xdg-open").isEmpty()},
                                         {"xdgTerminalExec",
                                          !QStandardPaths::findExecutable("xdg-terminal-exec").isEmpty()}});
    status.insert("reasons", Object{{"search", fd ? QJsonValue() : QJsonValue("fd_unavailable")},
                                    {"open", QJsonValue()},
                                    {"reveal", QJsonValue()}});
    return status;
}

int fileCommand(QStringList args)
{
    const QString action = args.isEmpty() ? QString() : args.takeFirst();
    const auto command = "file." + action;
    QStringList roots, positional;
    int limit = 50;
    while (!args.isEmpty()) {
        const auto token = args.takeFirst();
        if (token == "--") {
            positional.append(args);
            break;
        }
        if (token == "--format=json" ||
            (token == "--format" && !args.isEmpty() && args.takeFirst() == "json"))
            continue;
        if (action == "search" && token == "--root" && !args.isEmpty())
            roots << args.takeFirst();
        else if (action == "search" && token == "--limit" && !args.isEmpty())
            limit = args.takeFirst().toInt();
        else if (token.startsWith("--"))
            return error(command, "usage_error", "Invalid option: " + token);
        else
            positional << token;
    }
    DesktopFiles files;
    if (action == "status" && positional.isEmpty())
        return reply(command, fileStatus(files));
    if (positional.size() != 1 || (action != "search" && action != "open" && action != "reveal"))
        return error(command, "usage_error", "file status | search QUERY | open PATH | reveal PATH");
    QEventLoop loop;
    Object result;
    const auto receive = [&](auto, const QVariantMap &data) {
        result = Object::fromVariantMap(data);
        loop.quit();
    };
    if (action == "search") {
        if (roots.isEmpty())
            roots << QDir::homePath();
        QObject::connect(&files, &DesktopFiles::fileSearchFinished, &loop,
                         [&](int id, const QVariantMap &data) { receive(id, data); });
        files.searchRoots(positional.first(), 1, roots, limit);
    } else {
        QObject::connect(&files, &DesktopFiles::fileActionFinished, &loop,
                         [&](uint id, const QVariantMap &data) { receive(id, data); });
        files.requestFileAction(action, positional.first());
    }
    loop.exec();
    const auto failure = result.value("error");
    if (failure.isString()) {
        const auto reason = failure.toString();
        if (reason == "invalid_search")
            return error(command, reason, "Use existing absolute roots and a limit of 1–50");
        if (reason == "fd_unavailable")
            return error(command, reason, "fd or fdfind is not installed", 3);
        return error(command, reason, "File search failed", 5);
    }
    return reply(command, result,
                 failure.isObject() ? (failure.toObject().value("code") == "invalid_path" ? 2 : 5) : 0);
}

struct Probe {
    int code = -1;
    QByteArray output;
};
Probe probe(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments, QIODevice::ReadOnly);
    if (!process.waitForFinished(2500)) {
        process.kill();
        process.waitForFinished();
        return {};
    }
    return {process.exitStatus() == QProcess::NormalExit ? process.exitCode() : -1,
            process.readAllStandardOutput()};
}

Object inspect(const QString &program, const QStringList &args, const QString &command)
{
    const auto result = probe(sibling(program), args);
    const auto data = QJsonDocument::fromJson(result.output).object();
    if (result.code >= 0 && data.value("schemaVersion") == 1 && data.value("command") == command &&
        (result.code != 0 || data.value("ok").toBool()))
        return data;
    return {{"available", false},
            {"error",
             Object{{"code", "invalid_response"}, {"message", program + " did not return valid status"}}}};
}

int doctor(bool json)
{
    DesktopFiles files;
    const auto file = fileStatus(files);
    const auto keyboard = inspect("clavis-keyboard", {"status", "--format", "json"}, "keyboard.status");
    auto clipboard = inspect("clavis-clipboard", {"status", "--json"}, "clipboard.status");
    Object commands, features, services, units;
    QStringList missing;
    const auto check = [&](const QString &feature, const QStringList &needs) {
        bool ready = true;
        for (const auto &name : needs) {
            auto info = commands.value(name).toObject();
            if (info.isEmpty()) {
                auto path = name.startsWith("clavis-") ? sibling(name) : QStandardPaths::findExecutable(name);
                if (name == "fd" && path.isEmpty())
                    path = QStandardPaths::findExecutable("fdfind");
                const bool found =
                    !path.isEmpty() && QFileInfo(path).isExecutable() && QFileInfo(path).isFile();
                if (!found)
                    missing << name;
                info = {{"path", found ? QJsonValue(path) : QJsonValue()}, {"available", found}};
            }
            auto uses = info.value("features").toArray();
            uses.append(feature);
            info.insert("features", uses);
            commands.insert(name, info);
            ready &= info.value("available").toBool();
        }
        features.insert(feature, ready);
    };
    check("shell", {"qs"});
    check("ipc", {"qs"});
    check("sysmon", {"clavis-sysmon"});
    check("niri-config", {"clavis-niri-config", "niri"});
    check("file-search", {"fd"});
    check("record", {"clavis-recording", "gpu-screen-recorder"});
    check("record-region", {"clavis-recording", "gpu-screen-recorder", "slurp"});
    check("record-gif", {"clavis-recording", "gpu-screen-recorder", "ffmpeg"});
    check("audio", {"clavis-recording", "ffmpeg", "ffprobe", "pactl"});
    check("clipboard-list", {"clavis-clipboard", "cliphist"});
    check("clipboard-restore", {"clavis-clipboard", "cliphist", "wl-copy"});
    check("clipboard-watch", {"clavis-clipboard", "cliphist", "wl-paste"});
    check("keyboard", {"clavis-keyboard"});
    features.insert("keyboard", keyboard.value("available").toBool());
    features.insert("file-open", file.value("canOpen"));
    features.insert("file-reveal", file.value("canReveal"));
    bool active = true;
    for (const QString unit : {"niri.service", "clavis-shell.service", "clavis-clipboard.service"}) {
        auto state = probe("systemctl", {"--user", "show", unit,
                                         "--property=ActiveState,FragmentPath,DropInPaths,ExecStart"});
        Object props;
        for (const auto &line : state.output.split('\n')) {
            const auto eq = line.indexOf('=');
            if (eq > 0)
                props.insert(QString::fromUtf8(line.left(eq)), QString::fromUtf8(line.mid(eq + 1)));
        }
        const bool running = state.code == 0 && props.value("ActiveState") == "active";
        active &= running;
        services.insert(unit, running);
        units.insert(unit, props);
    }
    clipboard.insert("services", services);
    Array rules;
    for (const QString dir : {"/etc", "/run", "/usr/local/lib", "/usr/lib"}) {
        const QFileInfo path(dir + "/udev/rules.d/71-clavis-keyboard-leds.rules");
        if (path.exists() || path.isSymLink())
            rules.append(Object{{"path", path.filePath()}, {"symlinkTarget", path.symLinkTarget()}});
    }
    Object installation{{"executable", QCoreApplication::applicationFilePath()},
                        {"userUnits", units},
                        {"keyboardRules", rules}};
    const bool ready =
        active && keyboard.value("available").toBool() && clipboard.value("watcherRunning").toBool();
    const int code = missing.isEmpty() ? 0 : 3;
    if (!json) {
        QTextStream(stdout) << "Missing commands: "
                            << (missing.isEmpty() ? QString("none") : missing.join(", "))
                            << "\nRuntime ready: " << (ready ? "yes" : "no") << '\n';
        return code;
    }
    return reply("doctor",
                 {{"platform", QSysInfo::prettyProductName()},
                  {"commands", commands},
                  {"features", features},
                  {"missing", Array::fromStringList(missing)},
                  {"keyboard", keyboard},
                  {"clipboard", clipboard},
                  {"file", file},
                  {"installation", installation},
                  {"runtimeReady", ready}},
                 code);
}
} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    auto args = app.arguments().mid(1);
    const auto command = args.isEmpty() ? QString("--help") : args.takeFirst();
    if (command == "--help" || command == "-h") {
        QTextStream(stdout)
            << "clavis-ctl shell|ipc|sysmon|keyboard|record|audio|clipboard|file|doctor|version "
               "[arguments...]\n";
        return 0;
    }
    if (command == "ipc" || command == "shell")
        return quickshell(command, args);
    if (command == "file")
        return fileCommand(args);
    if (command == "record" || command == "audio")
        return execute(command, sibling("clavis-recording"), QStringList{command} + args);
    if (command == "sysmon" || command == "clipboard" || command == "keyboard")
        return execute(command, sibling("clavis-" + command), args);
    if (args.isEmpty() || args == QStringList{"--json"}) {
        if (command == "doctor")
            return doctor(!args.isEmpty());
        if (command == "version" || command == "--version" || command == "-V") {
            if (args.isEmpty()) {
                QTextStream(stdout) << "clavis-shell " << CLAVIS_RELEASE << '\n';
                return 0;
            }
            return reply("version", {{"name", "clavis-shell"},
                                     {"version", CLAVIS_RELEASE},
                                     {"commit", CLAVIS_COMMIT},
                                     {"implementation", "C++"},
                                     {"executable", app.applicationFilePath()}});
        }
    }
    return error(command, "usage_error", "Unknown command or arguments; see clavis-ctl --help");
}

#include "recording.h"

#include <QCommandLineParser>
#include <QCoreApplication>
#include <QJsonDocument>
#include <cerrno>
#include <csignal>
#include <cstdio>
#include <sys/stat.h>
#include <sys/wait.h>

namespace Recording {
namespace {
[[noreturn]] void usage(const QString &message) { throw Problem(Usage, "usage_error", message); }

void parse(Options &options, const QStringList &args)
{
    options.kind = args.value(1);
    options.action = args.value(2);
    options.json = args.contains("--json") || options.action == "watch";
    if (options.kind != "record" && !options.sound())
        usage("Expected record or audio");
    const bool start = options.action == "start";
    const bool watch = options.action == "watch";
    if (!start && !watch && options.action != "status" && options.action != "stop" &&
        (options.sound() || (options.action != "pause" && options.action != "resume")))
        usage("Unknown recording action");
    QCommandLineParser parser;
    if (watch)
        parser.addOption({"format", "Event format", "format", "jsonl"});
    else
        parser.addOption({"json", "Return JSON"});
    if (!options.sound() && (start || options.action == "stop"))
        parser.addOption({"clipboard", "Copy the completed file URI"});
    if (start) {
        parser.addOption({"output", "Output directory", "directory"});
        if (options.sound())
            parser.addOption({"source", "Audio source", "mic|system"});
        else {
            parser.addOption({"type", "Output format", "video|gif", "video"});
            parser.addOption({"target", "Capture target", "region|screen", "region"});
            parser.addOption({"geometry", "Compositor-logical region", "WIDTHxHEIGHT+X+Y"});
            parser.addOption({"audio", "Audio capture", "none|system", "none"});
            parser.addOption({"fps", "Frames per second", "fps", "60"});
        }
    }
    if (!parser.parse(args.mid(2)))
        usage(parser.errorText());
    if (!parser.positionalArguments().isEmpty())
        usage("Unexpected argument");
    if (watch && parser.value("format") != "jsonl")
        usage("Expected --format jsonl");
    if (!options.sound() && (start || options.action == "stop"))
        options.clipboard = parser.isSet("clipboard");
    if (!start)
        return;
    options.output = parser.value("output");
    if (options.sound()) {
        options.source = parser.value("source");
        if (options.source != "mic" && options.source != "system")
            usage("Source must be mic or system");
        return;
    }
    options.type = parser.value("type");
    options.target = parser.value("target");
    options.geometry = parser.value("geometry");
    options.audio = parser.value("audio");
    options.fps = parser.value("fps").toInt();
    if (options.type != "video" && options.type != "gif")
        usage("Type must be video or gif");
    if (options.target != "region" && options.target != "screen")
        usage("Target must be region or screen");
    if (options.audio != "none" && options.audio != "system")
        usage("Audio must be none or system");
    if (options.fps < 1 || options.fps > 240)
        usage("FPS must be between 1 and 240");
}

int failure(const Options &options, const Problem &problem)
{
    auto response = problem.extra;
    response["error"] = problem.error;
    respond(options, response, problem.status);
    return problem.status;
}

int perform(const Options &options, const Store &store)
{
    auto lock = store.lock();
    auto state = store.load();
    const auto action = options.action;
    if (action == "start" || action == "status")
        reconcile(options, store, state);
    if (action == "status" && state.value("state") == "error") {
        respond(options, state, StateFailure);
        return StateFailure;
    }
    Capture capture;
    if (action == "start") {
        if (active(state))
            throw Problem(Conflict,
                          options.sound() ? "audio_recording_already_active" : "recording_already_active",
                          "A recording is already active", state);
        capture = prepare(options, state);
    }
    try {
        if (action == "start")
            launch(options, store, state, capture);
        else if (action == "stop")
            stop(options, store, state);
        else if (action == "pause" || action == "resume")
            pause(options, store, state);
    } catch (const Problem &problem) {
        if (problem.status != StartFailure && problem.status != StopFailure &&
            problem.status != Postprocess && problem.status != Dependency)
            throw;
        state.remove("finalizerPid");
        state.remove("finalizerStartTicks");
        state["state"] = "error";
        state["error"] = problem.error;
        store.save(state);
        respond(options, state, problem.status);
        return problem.status;
    }
    lock = Fd();
    if (action == "stop" && !options.sound() && (options.clipboard || state.value("clipboard").toBool()))
        copyUri(state.value("outputPath").toString());
    respond(options, state, Success);
    return Success;
}

int execute(const Options &options)
{
    try {
        const Store store(options.kind);
        if (options.action == "watch")
            return watch(options, store);
        return perform(options, store);
    } catch (const Problem &problem) {
        if (options.action == "watch")
            return failure(options, Problem(StateFailure, "recording_watch_unavailable",
                                            problem.error["message"].toString()));
        return failure(options, problem);
    }
}

int runDetached(const Options &options)
{
    // The CLI waits for a synchronous reply, but a disappearing caller or
    // closed output pipe must not interrupt a launch commit or finalization.
    const pid_t child = fork();
    const auto detachedFailure = [&] {
        const bool start = options.action == "start";
        const auto code = start ? (options.sound() ? "audio_recorder_start_failed" : "recorder_start_failed")
                                : (options.sound() ? "audio_recorder_stop_failed" : "recorder_stop_failed");
        return failure(options, Problem(start ? StartFailure : StopFailure, code, systemError()));
    };
    if (child < 0)
        return detachedFailure();
    if (child == 0) {
        if (setsid() < 0)
            _exit(detachedFailure());
        _exit(execute(options));
    }
    int status = 0;
    while (waitpid(child, &status, 0) < 0) {
        if (errno != EINTR)
            return detachedFailure();
    }
    if (WIFEXITED(status))
        return WEXITSTATUS(status);
    return options.action == "start" ? StartFailure : StopFailure;
}
} // namespace

bool respond(const Options &options, QJsonObject state, int status, const QString &event)
{
    if (!state.contains("error"))
        state["error"] = QJsonValue::Null;
    state["schemaVersion"] = 1;
    state["command"] = options.command();
    state["ok"] = status == Success && state.value("error").isNull();
    if (!event.isEmpty())
        state["event"] = event;
    else if (options.action != "watch")
        state["exitCode"] = status;
    QByteArray bytes;
    FILE *stream = stdout;
    if (options.json)
        bytes = QJsonDocument(state).toJson(QJsonDocument::Compact);
    else if (status != Success) {
        stream = stderr;
        bytes = state.value("error").toObject()["message"].toString().toUtf8();
    } else if (options.command() == "record.start")
        bytes = "Screen recording started (PID " + QByteArray::number(state.value("pid").toInt()) + ")";
    else if (options.command() == "record.stop")
        bytes = "Screen recording saved to " + state.value("outputPath").toString().toUtf8();
    else if (options.command() == "record.status")
        bytes = "Screen recording state: " + state.value("state").toString().toUtf8();
    else
        bytes = "ok";
    bytes += '\n';
    return std::fwrite(bytes.constData(), 1, bytes.size(), stream) == size_t(bytes.size()) &&
           std::fflush(stream) == 0;
}
} // namespace Recording

int main(int argc, char **argv)
{
    using namespace Recording;
    umask(0077);
    std::signal(SIGPIPE, SIG_IGN);
    std::signal(SIGCHLD, SIG_DFL);
    QCoreApplication application(argc, argv);
    Options options;
    try {
        parse(options, application.arguments());
    } catch (const Problem &problem) {
        return failure(options, problem);
    }
    if (options.action == "watch")
        std::signal(SIGINT, [](int) { _exit(130); });
    // Keep an interactive slurp selection cancellable with its parent.
    const bool interactive = options.action == "start" && !options.sound() && options.target == "region" &&
                             options.geometry.isEmpty();
    if (options.action == "stop" || (options.action == "start" && !interactive))
        return runDetached(options);
    return execute(options);
}

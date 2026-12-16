#include "recording.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTemporaryFile>
#include <QUrl>
#include <QUuid>
#include <cmath>
#include <cstdio>
#include <fcntl.h>
#include <sys/stat.h>

namespace Recording {
namespace {
QString dependency(const QString &name)
{
    const auto path = QStandardPaths::findExecutable(name);
    if (path.isEmpty())
        throw Problem(Dependency, "dependency_missing", name + " is not installed", {{"dependency", name}},
                      {{"dependency", name}});
    return path;
}

struct Result {
    QByteArray data;
    QString error;
};

Result run(const QString &program, const QStringList &args, int timeout = 5000, const QByteArray &input = {})
{
    QProcess process;
    process.start(program, args);
    if (!process.waitForStarted(5000))
        return {{}, process.errorString()};
    if (!input.isEmpty())
        process.write(input);
    process.closeWriteChannel();
    if (!process.waitForFinished(timeout)) {
        process.kill();
        process.waitForFinished();
        return {{}, "Media tool timed out"};
    }
    if (process.exitStatus() != QProcess::NormalExit || process.exitCode() != 0) {
        const auto message = QString::fromUtf8(process.readAllStandardError().right(1024)).trimmed();
        return {{}, message.isEmpty() ? QFileInfo(program).fileName() + " failed" : message};
    }
    return {process.readAllStandardOutput(), {}};
}

bool usable(const QJsonObject &item)
{
    if (item["state"] == "UNAVAILABLE" || item["name"].toString().isEmpty() ||
        item["name"].toString().contains(QChar::Null))
        return false;
    const auto active = item["active_port"].toString();
    for (const auto &value : item["ports"].toArray()) {
        const auto port = value.toObject();
        if (port["name"] == active && port["availability"] == "not available")
            return false;
    }
    return true;
}

QJsonObject byName(const QJsonArray &items, const QString &name)
{
    for (const auto &value : items) {
        const auto item = value.toObject();
        if (!name.isEmpty() && item["name"] == name)
            return item;
    }
    return {};
}

QJsonObject resolveSource(const QString &source)
{
    const auto pactl = dependency("pactl");
    const auto query = [&](const QStringList &args) {
        const auto result = run(pactl, QStringList{"-f", "json"} + args);
        if (!result.error.isEmpty())
            throw Problem(Failure, "audio_server_unavailable", result.error);
        return QJsonDocument::fromJson(result.data);
    };
    const auto info = query({"info"});
    const auto sources = query({"list", "sources"});
    const auto sinks = query({"list", "sinks"});
    if (!info.isObject() || !sources.isArray() || !sinks.isArray())
        throw Problem(Failure, "invalid_pactl_json", "pactl returned an unexpected JSON shape");
    const bool system = source == "system";
    QJsonObject item;
    QString name;
    if (system) {
        const auto sink = info.object()["default_sink_name"].toString();
        item = byName(sinks.array(), sink);
        name = item.value("monitor_source").toString();
        if (!name.endsWith(".monitor") || !usable(byName(sources.array(), name)))
            throw Problem(Failure, "system_monitor_unavailable",
                          "Default output has no usable monitor source", {},
                          {{"defaultSink", sink}, {"monitorSource", name}});
    } else {
        const auto preferred = info.object()["default_source_name"].toString();
        for (const auto &value : sources.array()) {
            const auto candidate = value.toObject();
            const auto id = candidate["name"].toString();
            if (id.endsWith(".monitor") || !usable(candidate))
                continue;
            if (item.isEmpty() || id == preferred) {
                item = candidate;
                name = id;
            }
        }
        if (item.isEmpty())
            throw Problem(Failure, "microphone_unavailable", "No usable microphone source is available");
    }
    auto node = item.value("properties").toObject()["node.name"].toString();
    if (node.isEmpty())
        node = item.value("name").toString();
    return {{"type", source},
            {"name", name},
            {"nodeName", node},
            {"description", item.value("description").toString()},
            {"captureSink", system}};
}

QString expand(QString path)
{
    if (path == "~" || path.startsWith("~/"))
        path.replace(0, 1, QDir::homePath());
    return path;
}

QString directory(const Options &options)
{
    if (!options.output.isEmpty())
        return QDir(expand(options.output)).absolutePath();
    const auto key = options.sound() ? "XDG_MUSIC_DIR" : "XDG_VIDEOS_DIR";
    auto path = expand(qEnvironmentVariable(key).trimmed());
    if (!QDir::isAbsolutePath(path)) {
        const auto config = expand(qEnvironmentVariable("XDG_CONFIG_HOME", QDir::homePath() + "/.config"));
        QFile file(config + "/user-dirs.dirs");
        if (file.open(QIODevice::ReadOnly)) {
            const auto prefix = QByteArray(key) + "=\"";
            while (!file.atEnd()) {
                const auto line = file.readLine().trimmed();
                if (!line.startsWith(prefix) || !line.endsWith('"'))
                    continue;
                path = QString::fromUtf8(line.mid(prefix.size(), line.size() - prefix.size() - 1));
                path = expand(path.replace("${HOME}", QDir::homePath()).replace("$HOME", QDir::homePath()));
                break;
            }
        }
    }
    if (!QDir::isAbsolutePath(path))
        path = QDir::homePath() + (options.sound() ? "/Music" : "/Videos");
    return QDir::cleanPath(path + (options.sound() ? "/Recordings" : ""));
}

QString geometry(const QString &value)
{
    static const QRegularExpression pattern(R"(^(\d+)x(\d+)\+(-?\d+)\+(-?\d+)$)");
    const auto match = pattern.match(value.trimmed());
    if (!match.hasMatch())
        return {};
    int fields[4];
    for (int i = 0; i < 4; ++i) {
        bool ok = false;
        fields[i] = match.captured(i + 1).toInt(&ok);
        if (!ok || (i < 2 && fields[i] <= 0))
            return {};
    }
    return QStringLiteral("%1x%2+%3+%4").arg(fields[0]).arg(fields[1]).arg(fields[2]).arg(fields[3]);
}

QStringList screenArguments(const Options &options, QJsonObject &state)
{
    QString region = geometry(options.geometry);
    if (options.target == "region" && region.isEmpty()) {
        const auto slurp = QStandardPaths::findExecutable("slurp");
        if (!slurp.isEmpty())
            region = geometry(QString::fromUtf8(run(slurp, {"-f", "%wx%h+%x+%y"}, -1).data));
        if (region.isEmpty())
            throw Problem(Usage, "selection_cancelled", "Screen region selection was cancelled",
                          {{"cancelled", true}});
    }
    state["type"] = options.type;
    state["target"] =
        QJsonObject{{"type", options.target},
                    {"geometry", region.isEmpty() ? QJsonValue(QJsonValue::Null) : QJsonValue(region)}};
    state["fps"] = options.fps;
    state["audio"] = options.audio;
    if (options.clipboard)
        state["clipboard"] = true;
    QStringList args{"-w", options.target};
    if (options.target == "region")
        args << "-region" << region;
    args << "-f" << QString::number(options.fps);
    if (options.audio == "system")
        args << "-a" << "default_output" << "-ac" << "aac";
    args << "-o";
    return args;
}

double probe(const QString &temporary)
{
    const auto result =
        run(dependency("ffprobe"),
            {"-v", "error", "-show_entries", "format=duration:stream=codec_type", "-of", "json", temporary},
            10000);
    const auto data = QJsonDocument::fromJson(result.data).object();
    const auto value = data["format"].toObject().value("duration");
    const auto duration = value.isString() ? value.toString().toDouble() : value.toDouble();
    if (duration > 0 && std::isfinite(duration)) {
        for (const auto &stream : data["streams"].toArray()) {
            if (stream.toObject()["codec_type"] == "audio")
                return duration;
        }
    }
    throw Problem(Postprocess, "audio_output_invalid",
                  result.error.isEmpty() ? "ffprobe found no non-empty audio stream" : result.error);
}

QString fileId(const struct stat &s)
{
    return QString::number(qulonglong(s.st_dev)) + ':' + QString::number(qulonglong(s.st_ino));
}

bool validFile(const QString &path, const QString &expected = {}, bool allowEmpty = false)
{
    struct stat s{};
    return lstat(QFile::encodeName(path).constData(), &s) == 0 && S_ISREG(s.st_mode) &&
           (allowEmpty || s.st_size > 0) && s.st_nlink == 1 && s.st_uid == geteuid() &&
           (expected.isEmpty() || fileId(s) == expected);
}

void publish(const QString &source, const QString &output)
{
    if (renameat2(AT_FDCWD, QFile::encodeName(source).constData(), AT_FDCWD,
                  QFile::encodeName(output).constData(), RENAME_NOREPLACE) < 0)
        throw Problem(Postprocess, "recording_finalize_failed", "Cannot publish recording: " + systemError());
}
} // namespace

Capture prepare(const Options &options, QJsonObject &state)
{
    Capture capture;
    capture.program = dependency(options.recorder());
    const auto id = QUuid::createUuid().toString(QUuid::Id128);
    state = idle();
    if (options.sound()) {
        dependency("ffprobe");
        const auto source = resolveSource(options.source);
        state["source"] = source;
        capture.arguments = {"-hide_banner", "-nostdin",  "-loglevel",  "warning",
                             "-f",           "pulse",     "-i",         source["name"].toString(),
                             "-vn",          "-c:a",      "aac",        "-b:a",
                             "192k",         "-movflags", "+faststart", "-y"};
    } else {
        if (options.type == "gif")
            dependency("ffmpeg");
        capture.arguments = screenArguments(options, state);
    }
    const auto dir = directory(options);
    if (!QDir().mkpath(dir))
        throw Problem(Failure, "output_directory_unwritable", "Cannot create output directory");
    const auto resolved = QFileInfo(dir).canonicalFilePath();
    const QDir output(resolved);
    struct stat s{};
    if (resolved.isEmpty() || stat(QFile::encodeName(resolved).constData(), &s) < 0 ||
        s.st_uid != geteuid() || (s.st_mode & 0022) ||
        access(QFile::encodeName(dir).constData(), W_OK | X_OK) < 0)
        throw Problem(Failure, "output_directory_unwritable",
                      "Output directory must be writable and protected from other users");
    const auto date = QDateTime::currentDateTime();
    const auto stem = options.sound()
                          ? QString(options.source == "system" ? "system_" : "microphone_") +
                                date.toString("yyyyMMdd_HHmmss_") + id.left(8)
                          : "recording_" + date.toString("yyyyMMdd_HH-mm-ss_") + QString::number(getpid());
    const auto path = output.filePath(stem + (options.sound()         ? ".m4a"
                                              : options.type == "gif" ? ".gif"
                                                                      : ".mp4"));
    const auto temporary = output.filePath("." + stem + (options.sound() ? ".partial.m4a" : ".partial.mp4"));
    if (QFileInfo::exists(path) || QFileInfo(path).isSymLink())
        throw Problem(Failure, "output_directory_unwritable", "Recording destination already exists");
    state["kind"] = options.kind;
    state["sessionId"] = id;
    state["state"] = "starting";
    state["startedAtMs"] = now();
    state["temporaryPath"] = temporary;
    state["outputPath"] = path;
    capture.arguments << temporary;
    const Fd reservation(
        open(QFile::encodeName(temporary).constData(), O_WRONLY | O_EXCL | O_CREAT | O_CLOEXEC, 0600));
    if (!reservation)
        throw Problem(Failure, "output_directory_unwritable", systemError());
    if (fstat(reservation.get(), &s) < 0) {
        QFile::remove(temporary);
        throw Problem(Failure, "output_directory_unwritable", "Cannot identify the reserved file");
    }
    state["temporaryFileId"] = fileId(s);
    return capture;
}

void discardReservation(const QJsonObject &state)
{
    const auto temporary = state["temporaryPath"].toString();
    const auto id = state["temporaryFileId"].toString();
    if (!id.isEmpty() && validFile(temporary, id, true))
        QFile::remove(temporary);
}

void finalize(const Options &options, QJsonObject &state)
{
    const auto temporary = state.value("temporaryPath").toString();
    const auto output = state.value("outputPath").toString();
    const bool gif = !options.sound() && state.value("type") == "gif";
    const auto id = state.value("temporaryFileId").toString();
    const QFileInfo target(output);
    const auto expected =
        "." + target.completeBaseName() + (options.sound() ? ".partial.m4a" : ".partial.mp4");
    if (!target.isAbsolute() ||
        target.suffix() != (options.sound() ? "m4a"
                            : gif           ? "gif"
                                            : "mp4") ||
        target.dir().filePath(expected) != temporary || !validFile(temporary, id))
        throw Problem(Postprocess, options.sound() ? "audio_output_invalid" : "recording_output_invalid",
                      "Recording output is invalid, missing or empty");
    if (options.sound())
        state["duration"] = probe(temporary);
    if (!gif) {
        if (!validFile(temporary, id))
            throw Problem(Postprocess, "recording_finalize_failed",
                          "Recording file changed during validation");
        publish(temporary, output);
        return;
    }
    // Never pass the destination to ffmpeg -y. A failed conversion or a
    // competing writer must not destroy the user's existing file or the MP4.
    QTemporaryFile staging(target.dir().filePath(".clavis-XXXXXX.gif"));
    if (!staging.open())
        throw Problem(Postprocess, "gif_conversion_failed", staging.errorString());
    const auto name = staging.fileName();
    staging.close();
    const auto filter =
        QStringLiteral(
            "fps=%1,split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=sierra2_4a")
            .arg(qBound(1, state.value("fps").toInt(60), 240));
    const auto result = run(dependency("ffmpeg"),
                            {"-hide_banner", "-nostdin", "-loglevel", "error", "-y", "-i", temporary,
                             "-filter_complex", filter, "-an", "-f", "gif", name},
                            -1);
    if (!result.error.isEmpty() || !validFile(name))
        throw Problem(Postprocess, "gif_conversion_failed",
                      result.error.isEmpty() ? "ffmpeg produced an empty GIF" : result.error);
    publish(name, output);
    staging.setAutoRemove(false);
    if (validFile(temporary, id))
        QFile::remove(temporary);
}

void copyUri(const QString &output)
{
    const auto program = QStandardPaths::findExecutable("wl-copy");
    if (!program.isEmpty())
        run(program, {"--type", "text/uri-list"}, 5000, QUrl::fromLocalFile(output).toEncoded() + '\n');
}
} // namespace Recording

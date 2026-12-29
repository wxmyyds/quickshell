#include "../screen_channel.h"
#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QThread>
#include <QUrl>
#include <QtTest>
#include <csignal>
#include <cstdio>
#include <memory>
#include <unistd.h>

namespace {
QByteArray readFile(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return file.readAll();
}

bool writeFile(const QString &path, const QByteArray &data)
{
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(data) == data.size();
}

// The test executable doubles as the isolated media tools. Copy, don't
// symlink: /proc/<pid>/exe should identify the actual executable under test.
int fixture(const QString &name, const QStringList &args)
{
    const auto mode = qEnvironmentVariable("FIXTURE");
    const auto home = qEnvironmentVariable("HOME");
    if (name == "pactl") {
        if (mode == "bad-server")
            return 1;
        if (args.last() == "info")
            puts(R"({"default_source_name":"disconnected","default_sink_name":"speakers"})");
        else if (args.last() == "sinks")
            puts(
                R"([{"name":"speakers","description":"Speakers","properties":{"node.name":"output.node"},"monitor_source":"speakers.monitor"}])");
        else if (mode == "no-source")
            puts("[]");
        else
            puts(
                R"([{"name":"disconnected","active_port":"jack","ports":[{"name":"jack","availability":"not available"}]},{"name":"speakers.monitor"},{"name":"usb","properties":{"node.name":"mic.node"},"description":"USB mic"}])");
        return 0;
    }
    if (name == "slurp") {
        writeFile(home + "/selector-opened", "yes");
        return 1;
    }
    if (name == "wl-copy") {
        QFile input;
        if (!input.open(stdin, QIODevice::ReadOnly))
            return 1;
        return writeFile(home + "/uri", input.readAll()) ? 0 : 1;
    }
    if (name == "ffprobe") {
        if (mode == "bad-probe")
            puts(R"({"format":{"duration":"2"},"streams":[{"codec_type":"video"}]})");
        else
            puts(R"({"format":{"duration":"1.25"},"streams":[{"codec_type":"audio"}]})");
        return 0;
    }
    if (name == "ffmpeg" && args.contains("-filter_complex")) {
        if (!writeFile(args.last(), "GIF89a"))
            return 1;
        if (mode == "hold") {
            writeFile(home + "/converting", "ready");
            for (int i = 0; i < 500 && !QFile::exists(home + "/release"); ++i)
                QThread::msleep(10);
        }
        return mode == "bad-gif" ? 1 : 0;
    }
    if (mode == "exit")
        return 1;
    std::signal(SIGINT, [](int) { _exit(0); });
    std::signal(SIGUSR2, [](int) {});
    alarm(20);
    const auto payload = name == "ffmpeg" ? args.value(args.indexOf("-i") + 1).toUtf8() : QByteArray("video");
    if (!writeFile(args.last(), payload))
        return 1;
    for (;;)
        ::pause();
}
} // namespace

class Contract : public QObject {
    Q_OBJECT
    std::unique_ptr<QTemporaryDir> dir;
    QString program;
    QProcessEnvironment env;
    QString path(const QString &name) const { return dir->filePath(name); }
    void start(QProcess &process, const QStringList &args)
    {
        process.setProcessEnvironment(env);
        process.setWorkingDirectory(dir->path());
        if (args.first() == "audio") {
            process.start(program, args, QIODevice::ReadOnly);
            return;
        }
        const QJsonObject request{{"schemaVersion", 1},
                                  {"action", args.at(1)},
                                  {"arguments", QJsonArray::fromStringList(args.mid(2))}};
        Recording::startScreenWorker(process, program, QJsonDocument(request).toJson(QJsonDocument::Compact));
    }
    QJsonObject command(const QStringList &args, int expected = 0)
    {
        QProcess process;
        start(process, args + QStringList{"--json"});
        const bool finished = process.waitForFinished(10000);
        const auto data = process.readAllStandardOutput();
        const auto reply = QJsonDocument::fromJson(data).object();
        if (!finished || process.exitStatus() != QProcess::NormalExit || process.exitCode() != expected ||
            reply["schemaVersion"].toInt() != 1 || reply["command"].toString() != args[0] + '.' + args[1] ||
            !reply["ok"].isBool() || reply["ok"].toBool() != (expected == 0) ||
            (expected == 0 ? !reply["error"].isNull()
                           : reply["error"].toObject()["message"].toString().isEmpty())) {
            QTest::qFail(
                qPrintable(args.join(' ') + ": " + QString::fromUtf8(data + process.readAllStandardError())),
                __FILE__, __LINE__);
        }
        return reply;
    }
    QJsonObject event(QProcess &process)
    {
        while (!process.canReadLine()) {
            if (!process.waitForReadyRead(5000))
                return {};
        }
        return QJsonDocument::fromJson(process.readLine()).object();
    }
    static QString code(const QJsonObject &reply) { return reply["error"].toObject()["code"].toString(); }
    static bool save(const QString &path, const QJsonObject &state)
    {
        QSaveFile file(path);
        if (!file.open(QIODevice::WriteOnly))
            return false;
        const auto data = QJsonDocument(state).toJson();
        return file.write(data) == data.size() && file.commit();
    }
  private slots:
    void init()
    {
        program = qEnvironmentVariable("CLAVIS_TEST_RECORDER");
        QVERIFY(QFileInfo(program).isExecutable());
        dir = std::make_unique<QTemporaryDir>();
        QVERIFY(dir->isValid());
        env = QProcessEnvironment();
        for (const auto key : {"XDG_RUNTIME_DIR", "XDG_CONFIG_HOME", "HOME", "PATH"})
            env.insert(key, dir->path());
        for (const auto tool : {"ffmpeg", "ffprobe", "gpu-screen-recorder", "wl-copy", "slurp", "pactl"})
            QVERIFY(QFile::copy(QCoreApplication::applicationFilePath(), path(tool)));
    }
    void cleanup() { dir.reset(); }

    void idleAndInvalidRequests()
    {
        for (const QString kind : {"record", "audio"}) {
            QProcess watcher;
            start(watcher, {kind, "watch", "--format", "jsonl"});
            const auto snapshot = event(watcher);
            QCOMPARE(snapshot["command"].toString(), kind + ".watch");
            QCOMPARE(snapshot["event"].toString(), "snapshot");
            QCOMPARE(snapshot["state"].toString(), "idle");
            QCOMPARE(snapshot["updatedAtMs"].toInteger(-1), 0);
            QVERIFY(snapshot["processStartTicks"].isNull());
            QVERIFY(snapshot["sessionId"].toString().isEmpty());
            QVERIFY(watcher.state() == QProcess::NotRunning || watcher.waitForFinished());
            QCOMPARE(watcher.exitCode(), 0);
            QVERIFY(!QFile::exists(path("key/" + kind + ".json")));
        }
        for (const QString &region : QStringList{"", "0x480+0+0", "640x480+0"}) {
            QStringList args{"record", "start", "--target", "region"};
            if (!region.isEmpty())
                args << "--geometry" << region;
            const auto invalid = command(args, 2);
            QCOMPARE(code(invalid), "usage_error");
            QVERIFY(!invalid["cancelled"].toBool());
            QVERIFY(!QFile::exists(path("selector-opened")));
            QVERIFY(!QFile::exists(path("key/record.json")));
            QVERIFY(!QFile::exists(path("Videos")));
        }
        QCOMPARE(code(command({"record", "start", "--fps", "241"}, 2)), "usage_error");
        QCOMPARE(code(command({"audio", "start"}, 2)), "usage_error");
        QVERIFY(QFile::remove(path("ffprobe")));
        QCOMPARE(code(command({"audio", "start", "--source", "mic"}, 3)), "dependency_missing");
    }

    void invalidScreenRequest()
    {
        const QByteArray status = R"({"schemaVersion":1,"action":"status","arguments":[]})";
        const QList<QByteArray> requests{
            "",
            "not JSON",
            status.leftJustified(64 * 1024 + 1),
            R"({"schemaVersion":2,"action":"status","arguments":[]})",
            R"({"schemaVersion":1,"action":"start","arguments":[false]})",
        };
        for (const auto &data : requests) {
            QProcess process;
            process.setProcessEnvironment(env);
            Recording::startScreenWorker(process, program, data);
            QVERIFY(process.waitForFinished(5000));
            QCOMPARE(process.exitCode(), 2);
            const auto reply = QJsonDocument::fromJson(process.readAllStandardOutput()).object();
            QCOMPARE(code(reply), "usage_error");
            QVERIFY(!QFile::exists(path("key/record.json")));
        }
    }

    void simultaneousAndReload()
    {
        QVERIFY(writeFile(path("user-dirs.dirs"), "XDG_MUSIC_DIR=\"$HOME/My Music\"\n"));
        const auto audio = command({"audio", "start", "--source", "mic"});
        const auto source = audio["source"].toObject();
        QCOMPARE(source["nodeName"].toString(), "mic.node");
        QVERIFY(!source["captureSink"].toBool());
        QVERIFY(audio["outputPath"].toString().startsWith(path("My Music/Recordings/microphone_")));
        const auto video =
            command({"record", "start", "--type", "gif", "--geometry", "640x480+-20+0", "--fps", "30",
                     "--audio", "system", "--output", path("my videos"), "--clipboard"});
        QVERIFY(video["temporaryPath"].toString().endsWith(".partial.mp4"));
        QCOMPARE(video["target"].toObject()["geometry"].toString(), "640x480+-20+0");
        QCOMPARE(code(command({"record", "start"}, 4)), "recording_already_active");
        QProcess first;
        start(first, {"record", "watch"});
        QCOMPARE(event(first).value("state").toString(), "recording");
        first.kill();
        QVERIFY(first.waitForFinished());
        QCOMPARE(command({"record", "status"}).value("sessionId"), video["sessionId"]);
        QProcess second;
        start(second, {"record", "watch", "--format", "jsonl"});
        QCOMPARE(event(second).value("event").toString(), "snapshot");
        const auto paused = command({"record", "pause"});
        QVERIFY(paused["updatedAtMs"].toInteger() > video["updatedAtMs"].toInteger());
        const auto changed = event(second);
        QCOMPARE(changed["event"].toString(), "changed");
        QCOMPARE(changed["state"].toString(), "paused");
        QCOMPARE(command({"record", "resume"}).value("state").toString(), "recording");
        const auto stop = command({"record", "stop"});
        QCOMPARE(stop["state"].toString(), "completed");
        QVERIFY(!QFile::exists(video["temporaryPath"].toString()));
        QCOMPARE(readFile(stop["outputPath"].toString()), "GIF89a");
        QCOMPARE(readFile(path("uri")),
                 QUrl::fromLocalFile(stop["outputPath"].toString()).toEncoded() + '\n');
        QVERIFY(second.state() == QProcess::NotRunning || second.waitForFinished(5000));
        QJsonObject last;
        while (second.canReadLine()) {
            last = event(second);
            QVERIFY(last.value("error").isNull());
        }
        QCOMPARE(last.value("updatedAtMs"), stop["updatedAtMs"]);
        QCOMPARE(last.value("state").toString(), "completed");
        QCOMPARE(command({"audio", "status"}).value("pid"), audio["pid"]);
        const auto result = command({"audio", "stop"});
        QCOMPARE(result["duration"].toDouble(), 1.25);
        QCOMPARE(readFile(result["outputPath"].toString()), "usb");
    }

    void systemAudioAndFailure()
    {
        env.insert("FIXTURE", "no-source");
        QCOMPARE(code(command({"audio", "start", "--source", "mic"}, 1)), "microphone_unavailable");
        QCOMPARE(code(command({"audio", "start", "--source", "system"}, 1)), "system_monitor_unavailable");
        env.insert("FIXTURE", "bad-server");
        QCOMPARE(code(command({"audio", "start", "--source", "system"}, 1)), "audio_server_unavailable");
        env.insert("FIXTURE", "bad-probe");
        const auto state = command({"audio", "start", "--source", "system"});
        QCOMPARE(state["source"].toObject()["nodeName"].toString(), "output.node");
        QVERIFY(state["source"].toObject()["captureSink"].toBool());
        const auto failed = command({"audio", "stop"}, 8);
        QCOMPARE(code(failed), "audio_output_invalid");
        QCOMPARE(readFile(state["temporaryPath"].toString()), "speakers.monitor");
        QVERIFY(!QFile::exists(state["outputPath"].toString()));
        QCOMPARE(command({"audio", "status"}, 5).value("state").toString(), "error");
    }

    void failedStartAndOutputProtection()
    {
        env.insert("FIXTURE", "exit");
        const auto failed = command({"record", "start", "--target", "screen"}, 6);
        QCOMPARE(code(failed), "recorder_start_failed");
        QCOMPARE(failed["pid"].toInt(), 0);
        QVERIFY(!QFile::exists(failed["temporaryPath"].toString()));
        env.insert("FIXTURE", "bad-gif");
        const auto gif = command({"record", "start", "--type", "gif", "--target", "screen"});
        QVERIFY(gif["updatedAtMs"].toInteger() > failed["updatedAtMs"].toInteger());
        QCOMPARE(code(command({"record", "stop"}, 8)), "gif_conversion_failed");
        QVERIFY(!QFile::exists(gif["outputPath"].toString()));
        QCOMPARE(readFile(gif["temporaryPath"].toString()), "video");
        const auto video = command({"record", "start", "--target", "screen"});
        QVERIFY(writeFile(video["outputPath"].toString(), "existing"));
        QCOMPARE(code(command({"record", "stop"}, 8)), "recording_finalize_failed");
        QCOMPARE(readFile(video["outputPath"].toString()), "existing");
        QCOMPARE(readFile(video["temporaryPath"].toString()), "video");
    }

    void substitutedRecording()
    {
        const auto state = command({"audio", "start", "--source", "mic"});
        const auto partial = state["temporaryPath"].toString();
        QVERIFY(QFile::rename(partial, path("original")));
        QVERIFY(writeFile(partial, "replacement"));
        QCOMPARE(code(command({"audio", "stop"}, 8)), "audio_output_invalid");
        QCOMPARE(readFile(partial), "replacement");
        QCOMPARE(readFile(path("original")), "usb");
        QVERIFY(!QFile::exists(state["outputPath"].toString()));
    }

    void detachedFinalization()
    {
        env.insert("FIXTURE", "hold");
        const auto gif = command({"record", "start", "--type", "gif", "--target", "screen"});
        QProcess live;
        start(live, {"record", "watch"});
        QCOMPARE(event(live).value("state").toString(), "recording");
        QProcess stop;
        start(stop, {"record", "stop", "--json"});
        QVERIFY(stop.waitForStarted());
        QTRY_VERIFY_WITH_TIMEOUT(QFile::exists(path("converting")), 3000);
        auto phase = event(live);
        if (phase.value("state") == "stopping")
            phase = event(live);
        QCOMPARE(phase.value("state").toString(), "finalizing");
        stop.kill();
        QVERIFY(stop.waitForFinished());
        QCOMPARE(code(command({"record", "status"}, 4)), "recording_busy");
        QProcess watcher;
        start(watcher, {"record", "watch"});
        QVERIFY(writeFile(path("release"), "go"));
        const auto completed = event(watcher);
        QCOMPARE(completed["state"].toString(), "completed");
        QCOMPARE(completed["event"].toString(), "snapshot");
        QCOMPARE(readFile(gif["outputPath"].toString()), "GIF89a");
        QCOMPARE(event(live).value("state").toString(), "completed");
        QVERIFY(live.state() == QProcess::NotRunning || live.waitForFinished());
        QVERIFY(watcher.state() == QProcess::NotRunning || watcher.waitForFinished());
    }

    void identityAndExit()
    {
        const auto recording = command({"audio", "start", "--source", "mic"});
        const auto file = path("key/audio.json");
        auto state = QJsonDocument::fromJson(readFile(file)).object();
        state.remove("recorderExecutable"); // v1 session
        state.remove("temporaryFileId");
        const auto original = state.value("temporaryPath").toString();
        state["temporaryPath"] = original.chopped(1);
        QVERIFY(save(file, state));
        QCOMPARE(code(command({"audio", "stop"}, 7)), "audio_recorder_identity_mismatch");
        state["temporaryPath"] = original;
        state["updatedAtMs"] = command({"audio", "status"}, 5).value("updatedAtMs").toInteger() + 1;
        QVERIFY(save(file, state));
        QCOMPARE(command({"audio", "status"}).value("pid"), recording["pid"]);
        QProcess watcher;
        start(watcher, {"audio", "watch"});
        QCOMPARE(event(watcher).value("state").toString(), "recording");
        const auto pid = recording["pid"].toInt();
        QVERIFY(pid > 1);
        QCOMPARE(::kill(pid, SIGKILL), 0);
        const auto error = event(watcher);
        QCOMPARE(error["event"].toString(), "changed");
        QCOMPARE(code(error), "recorder_exited");
        QVERIFY(watcher.state() == QProcess::NotRunning || watcher.waitForFinished());
        QCOMPARE(watcher.exitCode(), 0);
        QCOMPARE(command({"audio", "status"}, 5).value("updatedAtMs"), error["updatedAtMs"]);
    }

    void untrustedState()
    {
        command({"audio", "status"});
        const auto file = path("key/audio.json");
        const auto other = path("unrelated");
        QVERIFY(writeFile(other, "secret"));
        QVERIFY(QFile::link(other, file));
        QCOMPARE(code(command({"audio", "status"}, 5)), "state_failure");
        QCOMPARE(readFile(other), "secret");
        QProcess watcher;
        start(watcher, {"audio", "watch"});
        const auto error = event(watcher);
        QCOMPARE(code(error), "recording_watch_unavailable");
        QVERIFY(!error.contains("state"));
        QVERIFY(watcher.state() == QProcess::NotRunning || watcher.waitForFinished());
        QCOMPARE(watcher.exitCode(), 5);
        QVERIFY(QFile::remove(file));
        QVERIFY(writeFile(file, "{}"));
        QCOMPARE(code(command({"audio", "start", "--source", "mic"}, 5)), "state_failure");
        QCOMPARE(readFile(file), "{}");
    }
};

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const auto name = QFileInfo(app.applicationFilePath()).fileName();
    if (name != "clavis_recording_contract_test")
        return fixture(name, app.arguments());
    Contract test;
    return QTest::qExec(&test, argc, argv);
}
#include "contract_test.moc"

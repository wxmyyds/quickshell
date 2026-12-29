#include "runtime/recording_state.h"
#include <QJsonDocument>
#include <QtTest>

using Clavis::Runtime::RecordingState;

namespace {
QJsonObject session(const QString &command, const QString &state, int timestamp)
{
    QJsonObject data{{"schemaVersion", 1},
                     {"command", command},
                     {"ok", true},
                     {"error", QJsonValue::Null},
                     {"state", state},
                     {"sessionId", "one"},
                     {"updatedAtMs", timestamp},
                     {"startedAtMs", 1},
                     {"completedAtMs", 0},
                     {"processStartedAtMs", 1},
                     {"pid", 0},
                     {"processStartTicks", QJsonValue::Null},
                     {"temporaryPath", ""},
                     {"outputPath", "/out"}};
    if (command.endsWith(".watch"))
        data.insert("event", "changed");
    if (state == "error") {
        data.insert("ok", false);
        data.insert("error", QJsonObject{{"code", "audio_output_invalid"}, {"message", "No output"}});
    }
    return data;
}

QByteArray encode(const QJsonObject &value) { return QJsonDocument(value).toJson(QJsonDocument::Compact); }
} // namespace

class RecordingStateTest : public QObject {
    Q_OBJECT
  private slots:
    void commandsWithoutSessions()
    {
        RecordingState state;
        const auto busy = state.consume("record.status", R"({"schemaVersion":1,"command":"record.status",
            "ok":false,"error":{"code":"recording_busy","message":"Busy"}})",
                                        4);
        QVERIFY(!busy.ok);
        QCOMPARE(busy.error.value("code").toString(), "recording_busy");
        const auto invalid = state.consume("record.start", R"({"schemaVersion":1,"command":"record.start",
            "ok":false,"error":{"code":"usage_error","message":"Invalid region"}})",
                                           2);
        QVERIFY(!invalid.ok);
        QCOMPARE(invalid.error.value("code").toString(), "usage_error");
        QVERIFY(state.current().isEmpty());
    }

    void staleAndMalformedUpdates()
    {
        RecordingState state;
        const auto current = session("record.status", "recording", 8);
        QVERIFY(state.consume("record.status", encode(current)).ok);
        QVERIFY(state.active());
        QVERIFY(!state.consume("record.status", "not JSON").ok);
        QVERIFY(!state.consume("audio.status", encode(current)).ok);
        QVERIFY(!state.consume("record.status", encode(current), 1).ok);
        auto update = session("record.watch", "completed", 7);
        QVERIFY(!state.consume("record.watch", encode(update)).ok);
        update["updatedAtMs"] = 8;
        QVERIFY(!state.consume("record.watch", encode(update)).ok);
        update["sessionId"] = "other";
        QVERIFY(!state.consume("record.watch", encode(update)).ok);
        update["updatedAtMs"] = 9;
        update["schemaVersion"] = 2;
        QVERIFY(!state.consume("record.watch", encode(update)).ok);
        update["schemaVersion"] = 1;
        update.remove("startedAtMs");
        QVERIFY(!state.consume("record.watch", encode(update)).ok);
        QCOMPARE(state.current(), current);
    }

    void silentSnapshots()
    {
        RecordingState state;
        auto data = session("audio.watch", "completed", 2);
        data["event"] = "snapshot";
        const auto result = state.consume("audio.watch", encode(data));
        QVERIFY(result.ok && result.changed && result.snapshot && !result.saved);
        QVERIFY(!state.consume("audio.status", encode(session("audio.status", "completed", 2))).saved);
        QVERIFY(!state.active());
    }

    void stopAndWatchNotifyOnce()
    {
        for (const bool watchFirst : {true, false}) {
            RecordingState state;
            const QString first = watchFirst ? "audio.watch" : "audio.stop";
            const QString second = watchFirst ? "audio.stop" : "audio.watch";
            QVERIFY(state.consume(first, encode(session(first, "completed", 3))).saved);
            QVERIFY(!state.consume(second, encode(session(second, "completed", 3))).saved);
            auto error = session(first, "error", 5);
            error["sessionId"] = "two";
            const auto failed = state.consume(first, encode(error), watchFirst ? 0 : 7);
            QVERIFY(!failed.ok && !failed.saved && !failed.error.isEmpty());
            error["command"] = second;
            error["event"] = "changed";
            const auto duplicate = state.consume(second, encode(error), watchFirst ? 7 : 0);
            QVERIFY(!duplicate.ok && !duplicate.saved && duplicate.error.isEmpty());
        }
    }
};

QTEST_GUILESS_MAIN(RecordingStateTest)
#include "recording_state_test.moc"

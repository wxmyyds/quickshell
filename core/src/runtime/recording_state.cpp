#include "recording_state.h"
#include <QJsonDocument>

namespace Clavis::Runtime {
namespace {
bool activeState(const QString &state)
{
    return state == "starting" || state == "recording" || state == "paused" || state == "stopping" ||
           state == "finalizing";
}

bool validState(const QJsonObject &value)
{
    const auto state = value["state"].toString();
    if (!activeState(state) && state != "idle" && state != "completed" && state != "error")
        return false;
    if (!value["sessionId"].isString() || (state != "idle" && value["sessionId"].toString().isEmpty()))
        return false;
    for (const auto *key : {"updatedAtMs", "startedAtMs", "completedAtMs", "processStartedAtMs", "pid"}) {
        if (value[key].toInteger(-1) < 0)
            return false;
    }
    const auto ticks = value["processStartTicks"];
    return (state == "idle" || value["updatedAtMs"].toInteger() > 0) && value["temporaryPath"].isString() &&
           value["outputPath"].isString() && (ticks.isNull() || ticks.isString()) &&
           (state != "error" || value["error"].isObject());
}
} // namespace

bool RecordingState::active() const { return activeState(m_current.value("state").toString()); }

RecordingUpdate RecordingState::consume(const QString &command, const QByteArray &line, int exitCode)
{
    RecordingUpdate result;
    const auto value = QJsonDocument::fromJson(line).object();
    const auto invalid = [](const QString &code) {
        RecordingUpdate update;
        update.error = {{"code", code}};
        return update;
    };
    if (value["schemaVersion"].toInteger() != 1 || value["command"].toString() != command ||
        !value["ok"].isBool())
        return invalid("invalid_key_response");
    const auto error = value["error"].toObject();
    const bool success = value["ok"].toBool();
    if (success && (exitCode != 0 || !value["error"].isNull()))
        return invalid("invalid_key_response");
    if (!success) {
        if (error["code"].toString().isEmpty() || error["message"].toString().isEmpty())
            return invalid("invalid_key_response");
        result.error = error;
        result.cancelled = value["cancelled"].toBool();
        if (!value.contains("state"))
            return result;
    }
    const bool watching = command.endsWith(".watch");
    const auto event = value["event"].toString();
    if ((watching && event != "snapshot" && event != "changed") || !validState(value))
        return invalid("invalid_key_state");

    result.snapshot = command.endsWith(".status") || (watching && event == "snapshot");
    const auto timestamp = value["updatedAtMs"].toInteger();
    const auto previous = m_current.value("updatedAtMs").toInteger(-1);
    if (timestamp < previous || (timestamp == previous && value["sessionId"] != m_current.value("sessionId")))
        return invalid("stale_recording_state");
    // Each write advances updatedAtMs, even when two writes share a wall-clock millisecond.
    if (timestamp == previous && (value["state"] != m_current.value("state") ||
                                  value["outputPath"] != m_current.value("outputPath")))
        return invalid("invalid_key_state");
    const bool completed = value["state"] == "completed";
    if (success && ((command.endsWith(".stop") && !completed) ||
                    (command.endsWith(".start") && !activeState(value["state"].toString())) ||
                    (completed && value["outputPath"].toString().isEmpty())))
        return invalid("invalid_key_state");
    result.ok = success;
    result.changed = timestamp > previous;
    if (result.changed)
        m_current = value;
    // A snapshot restores state silently. An explicit command still gets its own result
    // if the snapshot happened to arrive before the command acknowledgement.
    const bool notify = !result.snapshot && (!watching || result.changed);
    if (!success && value["state"] == "error" && (watching || result.snapshot || result.changed ||
                                                  error == m_current.value("error").toObject())) {
        result.sessionError = true;
        if (notify && m_reportedErrorAt != timestamp)
            m_reportedErrorAt = timestamp;
        else
            result.error = {};
    }
    if (success && notify && completed && m_savedAt != timestamp) {
        m_savedAt = timestamp;
        result.saved = true;
    }
    return result;
}
} // namespace Clavis::Runtime

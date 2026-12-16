#include "recording.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QUuid>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <limits>
#include <sys/file.h>
#include <sys/stat.h>

namespace Recording {
Problem::Problem(ExitCode status, const QString &code, const QString &message, QJsonObject extra,
                 QJsonObject details)
    : status(status), error{{"code", code}, {"message", message}}, extra(std::move(extra))
{
    if (!details.isEmpty())
        error["details"] = details;
}

QString systemError() { return QString::fromLocal8Bit(std::strerror(errno)); }
qint64 now() { return QDateTime::currentMSecsSinceEpoch(); }

QJsonObject idle()
{
    return {{"schemaVersion", 1},
            {"state", "idle"},
            {"sessionId", ""},
            {"pid", 0},
            {"processStartTicks", QJsonValue::Null},
            {"processStartedAtMs", 0},
            {"startedAtMs", 0},
            {"completedAtMs", 0},
            {"updatedAtMs", 0},
            {"temporaryPath", ""},
            {"outputPath", ""},
            {"error", QJsonValue::Null}};
}

bool active(const QJsonObject &state)
{
    const auto phase = state["state"].toString();
    return phase == "starting" || phase == "recording" || phase == "paused" || phase == "stopping" ||
           phase == "finalizing";
}

namespace {
[[noreturn]] void invalid(const QString &message) { throw Problem(StateFailure, "state_failure", message); }

bool owned(int fd, bool directory)
{
    struct stat s{};
    return fstat(fd, &s) == 0 && s.st_uid == geteuid() &&
           (directory ? S_ISDIR(s.st_mode) : S_ISREG(s.st_mode) && s.st_nlink == 1) && !(s.st_mode & 0077);
}

bool valid(const QJsonObject &state, const QByteArray &kind)
{
    const auto phase = state["state"].toString();
    if (state["schemaVersion"].toInt() != 1 ||
        (state.contains("kind") && state["kind"].toString() != QString::fromLatin1(kind)) ||
        (!active(state) && phase != "idle" && phase != "completed" && phase != "error"))
        return false;
    for (const auto key : {"sessionId", "temporaryPath", "outputPath"}) {
        if (!state[key].isString() || state[key].toString().contains(QChar::Null))
            return false;
    }
    for (const auto key : {"updatedAtMs", "startedAtMs", "processStartedAtMs", "completedAtMs", "pid"}) {
        if (state[key].toInteger(-1) < 0)
            return false;
    }
    if (phase != "idle" && (state["sessionId"].toString().isEmpty() || !state["updatedAtMs"].toInteger()))
        return false;
    if (phase == "completed" && state["outputPath"].toString().isEmpty())
        return false;
    if (!state["processStartTicks"].isNull() && !state["processStartTicks"].isString())
        return false;
    const auto error = state["error"].toObject();
    return phase == "error" ? !error["code"].toString().isEmpty() && !error["message"].toString().isEmpty()
                            : state["error"].isNull();
}
} // namespace

// Keep the v1 filenames and flock ABI. Never chmod, follow a link to, or
// truncate an untrusted file. All mutations are relative to the pinned directory.
Store::Store(const QString &kind) : m_kind(kind.toLatin1())
{
    const auto path = qEnvironmentVariable("XDG_RUNTIME_DIR");
    constexpr int flags = O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC | O_RDONLY;
    const Fd runtime(
        QDir::isAbsolutePath(path) ? open(QFile::encodeName(QDir::cleanPath(path)).constData(), flags) : -1);
    if (!runtime || !owned(runtime.get(), true))
        throw Problem(StateFailure, "runtime_directory_unavailable",
                      "XDG_RUNTIME_DIR must be a private directory owned by the current user");
    if (mkdirat(runtime.get(), "key", 0700) < 0 && errno != EEXIST)
        throw Problem(StateFailure, "runtime_directory_unavailable", systemError());
    m_directory = Fd(openat(runtime.get(), "key", flags));
    if (!m_directory || !owned(m_directory.get(), true))
        throw Problem(StateFailure, "runtime_directory_unavailable", "Unsafe recording directory");
}

QByteArray Store::watchPath() const { return "/proc/self/fd/" + QByteArray::number(m_directory.get()); }

Fd Store::lock(bool wait) const
{
    Fd fd(openat(m_directory.get(), (m_kind + ".lock").constData(),
                 O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600));
    if (!fd || !owned(fd.get(), false))
        invalid("Unsafe or unavailable recording lock");
    while (flock(fd.get(), LOCK_EX | (wait ? 0 : LOCK_NB)) < 0) {
        if (errno == EINTR)
            continue;
        if (errno == EWOULDBLOCK)
            throw Problem(Conflict, "recording_busy", "Another recording operation is in progress");
        invalid(systemError());
    }
    return fd;
}

QJsonObject Store::load() const
{
    const Fd fd(
        openat(m_directory.get(), filename().constData(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK));
    if (!fd && errno == ENOENT)
        return idle();
    QFile file;
    if (!fd || !owned(fd.get(), false) || !file.open(fd.get(), QIODevice::ReadOnly) ||
        file.size() > 1024 * 1024)
        invalid("Unsafe or unreadable recording state");
    auto state = QJsonDocument::fromJson(file.readAll()).object();
    if (!valid(state, m_kind))
        invalid("Invalid recording state");
    return state;
}

void Store::save(QJsonObject &state) const
{
    const auto previous = load()["updatedAtMs"].toInteger();
    if (previous == std::numeric_limits<qint64>::max())
        invalid("Recording revision overflow");
    state["updatedAtMs"] = qMax(now(), previous + 1);
    if (!valid(state, m_kind))
        invalid("Cannot persist invalid recording state");
    const auto data = QJsonDocument(state).toJson(QJsonDocument::Compact) + '\n';
    if (data.size() > 1024 * 1024)
        invalid("Recording state too large");
    const auto name = "." + m_kind + "." + QUuid::createUuid().toByteArray(QUuid::Id128) + ".tmp";
    const Fd temp(openat(m_directory.get(), name.constData(), O_CREAT | O_WRONLY | O_EXCL | O_CLOEXEC, 0600));
    if (!temp)
        invalid(systemError());
    QFile file;
    if (!file.open(temp.get(), QIODevice::WriteOnly) || file.write(data) != data.size() || !file.flush() ||
        fsync(temp.get()) < 0 ||
        renameat(m_directory.get(), name.constData(), m_directory.get(), filename().constData()) < 0) {
        const auto reason = systemError();
        unlinkat(m_directory.get(), name.constData(), 0);
        invalid("Cannot save recording state: " + reason);
    }
}
} // namespace Recording

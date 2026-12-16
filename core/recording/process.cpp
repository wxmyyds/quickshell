#include "recording.h"

#include <QFile>
#include <QFileInfo>
#include <QScopeGuard>
#include <cerrno>
#include <csignal>
#include <fcntl.h>
#include <poll.h>
#include <spawn.h>
#include <sys/syscall.h>
#include <sys/wait.h>

namespace Recording {
namespace {
QByteArray proc(pid_t pid, const char *entry)
{
    QFile file(QStringLiteral("/proc/%1/%2").arg(pid).arg(QString::fromLatin1(entry)));
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return file.readAll();
}

quint64 ticks(pid_t pid)
{
    const auto stat = proc(pid, "stat");
    const auto end = stat.lastIndexOf(')');
    // comm can contain spaces and parentheses. Field 22, counting from field 3.
    return end < 0 ? 0 : stat.mid(end + 2).split(' ').value(19).toULongLong();
}

bool matches(const Options &options, const QJsonObject &state)
{
    const auto pid = state["pid"].toInt();
    const auto start = state["processStartTicks"].toString().toULongLong();
    const auto path = state["temporaryPath"].toString();
    if (pid <= 1 || !start || path.isEmpty() || ticks(pid) != start)
        return false;
    const QFileInfo dir(QStringLiteral("/proc/%1").arg(pid));
    if (dir.ownerId() != geteuid())
        return false;
    const auto exe = QFile::symLinkTarget(dir.filePath() + "/exe");
    if (QFileInfo(exe).fileName() != options.recorder())
        return false;
    if (state.contains("recorderExecutable") && state["recorderExecutable"].toString() != exe)
        return false;
    // Both v1 launchers put the verbatim output path last, following -o / -y.
    // Never use a substring match, comm, argv[0], or a PID alone as proof.
    auto argv = proc(pid, "cmdline").split('\0');
    if (!argv.isEmpty() && argv.last().isEmpty())
        argv.removeLast();
    return argv.size() >= 3 && argv.last() == QFile::encodeName(path) &&
           argv.at(argv.size() - 2) == (options.sound() ? "-y" : "-o");
}

void clearProcess(QJsonObject &state)
{
    state["pid"] = 0;
    state["processStartTicks"] = QJsonValue::Null;
}

int sendSignal(int fd, int sig) { return syscall(SYS_pidfd_send_signal, fd, sig, nullptr, 0); }

bool waitExit(int fd, int timeout)
{
    pollfd event{fd, POLLIN, 0};
    int result;
    do {
        result = ::poll(&event, 1, timeout);
    } while (result < 0 && errno == EINTR);
    return result > 0 && (event.revents & (POLLIN | POLLHUP));
}

pid_t spawn(const Capture &capture)
{
    QList<QByteArray> args{QFile::encodeName(capture.program)};
    for (const auto &arg : capture.arguments)
        args.append(QFile::encodeName(arg));
    QList<char *> argv;
    for (auto &arg : args)
        argv.append(arg.data());
    argv.append(nullptr);
    posix_spawnattr_t attr;
    posix_spawn_file_actions_t files;
    if (posix_spawnattr_init(&attr))
        return -1;
    const auto freeAttr = qScopeGuard([&] { posix_spawnattr_destroy(&attr); });
    if (posix_spawn_file_actions_init(&files))
        return -1;
    const auto freeFiles = qScopeGuard([&] { posix_spawn_file_actions_destroy(&files); });
    sigset_t empty, defaults;
    sigemptyset(&empty);
    sigemptyset(&defaults);
    for (int sig : {SIGINT, SIGTERM, SIGHUP, SIGUSR2, SIGPIPE})
        sigaddset(&defaults, sig);
    if (posix_spawnattr_setsigmask(&attr, &empty) || posix_spawnattr_setsigdefault(&attr, &defaults) ||
        posix_spawnattr_setflags(&attr, POSIX_SPAWN_SETSID | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK))
        return -1;
    for (int fd : {0, 1, 2}) {
        if (posix_spawn_file_actions_addopen(&files, fd, "/dev/null", fd == 0 ? O_RDONLY : O_WRONLY, 0))
            return -1;
    }
    pid_t pid = -1;
    if (posix_spawn(&pid, argv.first(), &files, &attr, argv.data(), environ))
        return -1;
    return pid;
}

bool terminate(const Options &options, const QJsonObject &state, int fd)
{
    const auto code = options.sound() ? "audio_recorder_stop_failed" : "recorder_stop_failed";
    bool forced = false;
    for (int sig : {SIGINT, SIGTERM, SIGKILL}) {
        if (!matches(options, state)) {
            if (waitExit(fd, 0))
                return forced;
            throw Problem(StopFailure, code, "Recorder identity changed during stop");
        }
        if (sendSignal(fd, sig) < 0) {
            if (errno == ESRCH)
                return forced;
            throw Problem(StopFailure, code, systemError());
        }
        forced = sig != SIGINT;
        if (waitExit(fd, 2000))
            return forced;
    }
    throw Problem(StopFailure, code, "Timed out stopping the recorder");
}

Fd verified(const Options &options, const QJsonObject &state)
{
    if (!matches(options, state))
        return Fd();
    Fd fd(syscall(SYS_pidfd_open, state["pid"].toInt(), 0));
    if (!fd && errno != ESRCH)
        throw Problem(StateFailure, "state_failure", "Cannot open recorder pidfd: " + systemError());
    if (!fd || !matches(options, state) || waitExit(fd.get(), 0))
        return Fd();
    return fd;
}

} // namespace

Fd monitor(const Options &options, const QJsonObject &state)
{
    // During normal stop the recorder exits before the writer publishes the
    // result. Observe that writer instead, but never signal it. A v1 writer
    // lacks these fields; the blocking lock is its synchronization point.
    if (state["state"] != "stopping" && state["state"] != "finalizing")
        return verified(options, state);
    const auto pid = state["finalizerPid"].toInt();
    const auto start = state["finalizerStartTicks"].toString().toULongLong();
    if (pid <= 1 || !start || ticks(pid) != start)
        return Fd();
    Fd fd(syscall(SYS_pidfd_open, pid, 0));
    if (!fd || ticks(pid) != start ||
        QFile::symLinkTarget(QStringLiteral("/proc/%1/exe").arg(pid)) !=
            QFile::symLinkTarget("/proc/self/exe"))
        return Fd();
    return fd;
}

void launch(const Options &options, const Store &store, QJsonObject &state, const Capture &capture)
{
    const auto code = options.sound() ? "audio_recorder_start_failed" : "recorder_start_failed";
    const auto pid = spawn(capture);
    // Keep ownership as an unreaped direct child until the state commit. Even
    // if exec/verification or persistence fails, this PID cannot be recycled.
    auto rollback = qScopeGuard([&] {
        if (pid > 1) {
            ::kill(pid, SIGKILL);
            while (waitpid(pid, nullptr, 0) < 0 && errno == EINTR) {
            }
        }
        clearProcess(state);
        discardReservation(state);
    });
    if (pid <= 1)
        throw Problem(StartFailure, code, "Could not start " + options.recorder());
    state["pid"] = pid;
    state["processStartTicks"] = QString::number(ticks(pid));
    state["recorderExecutable"] = QFileInfo(capture.program).canonicalFilePath();
    state["processStartedAtMs"] = now();
    const auto fd = verified(options, state);
    if (!fd || waitExit(fd.get(), 100) || !matches(options, state))
        throw Problem(StartFailure, code, "Recorder exited or could not be verified");
    state["state"] = "recording";
    store.save(state);
    rollback.dismiss();
}

void reconcile(const Options &options, const Store &store, QJsonObject &state)
{
    const auto phase = state.value("state").toString();
    const bool recover = phase == "error" && state.value("pid").toInt() > 1;
    if (!active(state) && !recover)
        return;
    state.remove("finalizerPid");
    state.remove("finalizerStartTicks");
    if (verified(options, state)) {
        // A live process after a failed start or interrupted stop is only
        // recoverable with the complete original identity, never by scanning.
        if (!recover && phase != "stopping" && phase != "finalizing")
            return;
        state["state"] = "recording";
        state["error"] = QJsonValue::Null;
    } else {
        if (recover)
            return;
        clearProcess(state);
        state["state"] = "error";
        state["error"] =
            Problem(StateFailure, "recorder_exited", options.recorder() + " is no longer running").error;
    }
    store.save(state);
}

void pause(const Options &options, const Store &store, QJsonObject &state)
{
    const auto phase = state.value("state").toString();
    const auto fd = verified(options, state);
    if ((phase != "recording" && phase != "paused") || !fd)
        throw Problem(StateFailure, "no_active_recording", "There is no verified screen recording", state);
    const QString desired = options.action == "pause" ? "paused" : "recording";
    if (phase == desired)
        return;
    if (sendSignal(fd.get(), SIGUSR2) < 0)
        throw Problem(Failure, "recorder_pause_failed", systemError(), state);
    state["state"] = desired;
    store.save(state);
}

void stop(const Options &options, const Store &store, QJsonObject &state)
{
    const auto phase = state.value("state").toString();
    if (phase != "recording" && phase != "starting" && (options.sound() || phase != "paused"))
        throw Problem(StateFailure, options.sound() ? "no_active_audio_recording" : "no_active_recording",
                      "There is no active recording", state);
    const auto fd = verified(options, state);
    if (!fd) {
        clearProcess(state);
        throw Problem(StopFailure,
                      options.sound() ? "audio_recorder_identity_mismatch" : "recorder_identity_mismatch",
                      "Refusing to stop an unverified recorder process");
    }
    state["state"] = "stopping";
    state["finalizerPid"] = getpid();
    state["finalizerStartTicks"] = QString::number(ticks(getpid()));
    store.save(state);
    const bool forced = terminate(options, state, fd.get());
    clearProcess(state);
    state["state"] = "finalizing";
    if (options.sound() || forced)
        state["stopForced"] = forced;
    store.save(state);
    finalize(options, state);
    state.remove("finalizerPid");
    state.remove("finalizerStartTicks");
    state["state"] = "completed";
    state["error"] = QJsonValue::Null;
    state["temporaryPath"] = "";
    state["completedAtMs"] = now();
    store.save(state);
}
} // namespace Recording

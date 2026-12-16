#include "clipboard.h"

#include <QCoreApplication>
#include <QDeadlineTimer>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QThread>
#include <cerrno>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

namespace Clipboard {
Tools::Tools()
    : history(QStandardPaths::findExecutable("cliphist")), copy(QStandardPaths::findExecutable("wl-copy")),
      paste(QStandardPaths::findExecutable("wl-paste"))
{}
QJsonObject Tools::dependencies() const
{
    return {{"cliphist", !history.isEmpty()}, {"wlCopy", !copy.isEmpty()}, {"wlPaste", !paste.isEmpty()}};
}
QJsonObject Tools::common() const
{
    return {{"dependencies", dependencies()},
            {"capabilities", QJsonObject{{"inspect", true},
                                         {"preview", true},
                                         {"mimeRestore", true},
                                         {"mimeAwareStore", true},
                                         {"singleRepresentation", true},
                                         {"multiMime", false},
                                         {"originalMimePreserved", false}}}};
}

Output run(const QString &program, const QStringList &args, const QByteArray &input)
{
    Output result;
    QProcess child;
    child.setStandardErrorFile(QProcess::nullDevice());
    // Drain while waiting, not after exit: a malformed offer must not cause
    // unbounded buffering. Child diagnostics can contain clipboard contents.
    auto drain = [&] {
        auto chunk = child.readAllStandardOutput();
        if (result.oversized)
            return;
        if (chunk.size() > MaxPayload - result.bytes.size()) {
            result.oversized = true;
            child.kill();
        } else
            result.bytes.append(chunk);
    };
    QObject::connect(&child, &QProcess::readyReadStandardOutput, drain);
    QDeadlineTimer deadline(10000);
    child.start(program, args);
    if (!child.waitForStarted(deadline.remainingTime())) {
        if (child.state() != QProcess::NotRunning) {
            child.kill();
            child.waitForFinished(1000);
        }
        return result;
    }
    bool sent = input.isEmpty() || child.write(input) == input.size();
    child.closeWriteChannel();
    if (!sent || !child.waitForFinished(deadline.remainingTime())) {
        child.kill();
        child.waitForFinished(1000);
        return result;
    }
    drain();
    result.ok = !result.oversized && child.exitStatus() == QProcess::NormalExit && child.exitCode() == 0 &&
                child.error() != QProcess::WriteError;
    return result;
}

// A foreground selection owner must survive this short-lived CLI, but startup
// errors must still reach the caller. Never put bytes in argv or a disk file.
bool publish(const QString &program, const QString &mime, const QByteArray &bytes)
{
    const auto executable = QFile::encodeName(program);
    const auto type = mime.toUtf8();
    int pipeFds[2];
    if (::pipe2(pipeFds, O_CLOEXEC) != 0)
        return false;
    const auto pid = ::fork();
    if (pid == 0) {
        int sink = ::open("/dev/null", O_WRONLY);
        if (::setsid() < 0 || sink < 0 || ::dup2(pipeFds[0], STDIN_FILENO) < 0 ||
            ::dup2(sink, STDOUT_FILENO) < 0 || ::dup2(sink, STDERR_FILENO) < 0)
            _exit(126);
        ::close(sink);
        ::execl(executable.constData(), executable.constData(), "--foreground", "--type", type.constData(),
                nullptr);
        _exit(127);
    }
    ::close(pipeFds[0]);
    if (pid < 0) {
        ::close(pipeFds[1]);
        return false;
    }
    ::signal(SIGPIPE, SIG_IGN);
    pollfd output{pipeFds[1], POLLOUT, 0};
    QDeadlineTimer deadline(10000);
    qsizetype sent = 0;
    if (::fcntl(output.fd, F_SETFL, O_NONBLOCK) == 0) {
        while (sent < bytes.size() && !deadline.hasExpired()) {
            auto n = ::write(output.fd, bytes.constData() + sent, bytes.size() - sent);
            if (n > 0)
                sent += n;
            else if (n < 0 && errno == EINTR)
                continue;
            else if (n < 0 && errno == EAGAIN) {
                if (::poll(&output, 1, deadline.remainingTime()) < 0 && errno != EINTR)
                    break;
            } else
                break;
        }
    }
    ::close(output.fd);
    int status = 0;
    if (sent != bytes.size()) {
        ::kill(pid, SIGKILL);
        while (::waitpid(pid, &status, 0) < 0 && errno == EINTR) {
        }
        return false;
    }
    QDeadlineTimer startup(250);
    for (;;) {
        auto result = ::waitpid(pid, &status, WNOHANG);
        if (result == pid)
            return WIFEXITED(status) && WEXITSTATUS(status) == 0;
        if (result < 0 && errno != EINTR)
            return false;
        if (startup.hasExpired())
            return true;
        QThread::msleep(10);
    }
}

namespace {
enum class Lock { Acquired, Busy, Unavailable, Failed };
Lock acquire(QFile &lock)
{
    const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR").trimmed();
    if (runtime.isEmpty() || !QDir::isAbsolutePath(runtime))
        return Lock::Unavailable;
    const auto dir = runtime + "/key";
    if (!QDir().mkpath(dir))
        return Lock::Failed;
    int fd = ::open(QFile::encodeName(dir + "/clipboard-watch.lock").constData(),
                    O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0)
        return Lock::Failed;
    if (!lock.open(fd, QIODevice::ReadWrite, QFile::AutoCloseHandle)) {
        ::close(fd);
        return Lock::Failed;
    }
    struct stat info{};
    if (::fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_uid != ::geteuid() ||
        info.st_nlink != 1 || ::fchmod(fd, 0600) != 0)
        return Lock::Failed;
    if (::flock(fd, LOCK_EX | LOCK_NB) == 0)
        return Lock::Acquired;
    return errno == EWOULDBLOCK ? Lock::Busy : Lock::Failed;
}
} // namespace

bool watcherRunning()
{
    QFile lock;
    return acquire(lock) == Lock::Busy;
}

Result watch(const Tools &tools)
{
    if (tools.history.isEmpty() || tools.paste.isEmpty())
        return fail(Dependency, "clipboard_dependency_unavailable",
                    "cliphist and wl-paste are required for the watcher",
                    {{"dependencies", tools.dependencies()}});
    QFile lock;
    switch (acquire(lock)) {
    case Lock::Unavailable:
        return fail(Failure, "runtime_directory_unavailable",
                    "XDG_RUNTIME_DIR is required for the clipboard watcher");
    case Lock::Busy:
        return fail(Failure, "clipboard_watcher_already_running", "a clipboard watcher is already active");
    case Lock::Failed:
        return fail(Failure, "watcher_lock_failed", "unable to lock clipboard watcher");
    case Lock::Acquired:
        break;
    }
    // Replace ourselves so systemd tracks wl-paste and the same flock covers
    // its entire lifetime, including across upgrades from the previous watcher.
    if (::fcntl(lock.handle(), F_SETFD, 0) < 0)
        return fail(Failure, "watcher_lock_failed", "unable to inherit watcher lock");
    const auto paste = QFile::encodeName(tools.paste);
    const auto self = QFile::encodeName(QCoreApplication::applicationFilePath());
    ::execl(paste.constData(), paste.constData(), "--watch", self.constData(), "store", "--stdin", nullptr);
    return fail(Failure, "clipboard_watch_failed", "unable to start wl-paste watcher");
}
} // namespace Clipboard

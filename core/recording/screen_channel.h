#pragma once

#include <QProcess>
#include <QScopeGuard>
#include <cerrno>
#include <sys/socket.h>
#include <unistd.h>

namespace Recording {
// Queue exactly one request before starting the worker. The child can read it
// without waiting for EOF, even if the QML engine disappears during launch.
inline void startScreenWorker(QProcess &process, const QString &program, const QByteArray &request)
{
    int sockets[2] = {-1, -1};
    int error = 0;
    if (::socketpair(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0, sockets) < 0)
        error = errno;
    else if (::send(sockets[0], request.constData(), request.size(), MSG_DONTWAIT | MSG_NOSIGNAL) < 0)
        error = errno;
    const auto cleanup = qScopeGuard([&] {
        for (int fd : sockets) {
            if (fd >= 0)
                ::close(fd);
        }
    });
    process.setChildProcessModifier([&process, error, fd = sockets[1]] {
        if (error)
            process.failChildProcessModifier("screen request", error);
        if (::dup2(fd, STDIN_FILENO) < 0)
            process.failChildProcessModifier("screen channel", errno);
    });
    process.start(program, {}, QIODevice::ReadOnly);
}
} // namespace Recording

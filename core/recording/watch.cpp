#include "recording.h"

#include <cerrno>
#include <poll.h>
#include <sys/inotify.h>

namespace Recording {
namespace {
[[noreturn]] void unavailable(const QString &message)
{
    throw Problem(StateFailure, "recording_watch_unavailable", message);
}

bool changed(int fd, const QByteArray &filename)
{
    alignas(inotify_event) char buffer[65536];
    const auto count = ::read(fd, buffer, sizeof buffer);
    if (count < 0 && (errno == EINTR || errno == EAGAIN))
        return false;
    if (count <= 0)
        unavailable("Cannot read recording events");
    bool relevant = false;
    for (ssize_t offset = 0; offset < count;) {
        const auto *event = reinterpret_cast<const inotify_event *>(buffer + offset);
        if (event->mask & (IN_IGNORED | IN_MOVE_SELF | IN_DELETE_SELF | IN_UNMOUNT))
            unavailable("Recording directory watch was removed");
        if ((event->mask & IN_Q_OVERFLOW) || (event->len && filename == event->name))
            relevant = true;
        offset += sizeof(inotify_event) + event->len;
    }
    return relevant;
}

QJsonObject snapshot(const Options &options, const Store &store)
{
    // The writer holds this through stop and postprocessing. Always reload
    // after acquiring it; a different session may already have taken over.
    const auto lock = store.lock(true);
    auto state = store.load();
    reconcile(options, store, state);
    return state;
}
} // namespace

int watch(const Options &options, const Store &store)
{
    const Fd events(inotify_init1(IN_NONBLOCK | IN_CLOEXEC));
    if (!events || inotify_add_watch(events.get(), store.watchPath().constData(),
                                     IN_MOVED_TO | IN_DELETE_SELF | IN_MOVE_SELF) < 0)
        unavailable(systemError());
    auto current = snapshot(options, store);
    QJsonObject previous;
    for (;;) {
        Fd process;
        if (active(current)) {
            process = monitor(options, current);
            if (!process) {
                current = snapshot(options, store);
                continue;
            }
        }
        if (current != previous) {
            if (!respond(options, current, Success, previous.isEmpty() ? "snapshot" : "changed"))
                return Success;
            previous = current;
        }
        if (!active(current))
            return Success;
        // Observe the pipe too: disconnects need no heartbeat or polling timer.
        pollfd fds[] = {{events.get(), POLLIN, 0}, {process.get(), POLLIN, 0}, {STDOUT_FILENO, 0, 0}};
        int result;
        do {
            result = ::poll(fds, 3, -1);
        } while (result < 0 && errno == EINTR);
        if (result < 0)
            unavailable(systemError());
        if (fds[2].revents)
            return Success;
        if ((fds[0].revents | fds[1].revents) & (POLLERR | POLLNVAL))
            unavailable("Recording subscription failed");
        const bool update = fds[0].revents && changed(events.get(), store.filename());
        if (update || fds[1].revents) {
            current = store.load();
            // A stop already committed its writer identity before signalling.
            // Follow it through finalizing; otherwise serialize exit recovery.
            if (fds[1].revents && !monitor(options, current))
                current = snapshot(options, store);
        }
    }
}
} // namespace Recording

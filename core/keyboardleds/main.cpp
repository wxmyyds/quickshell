#include "keyboardleds.h"

#include <QByteArray>
#include <QJsonDocument>
#include <QScopeGuard>

#include <cerrno>
#include <csignal>
#include <cstdio>
#include <cstring>
#include <memory>
#include <string_view>
#include <vector>

#include <fcntl.h>
#include <libudev.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <unistd.h>

namespace {

constexpr int stateFailure = 5;

// EV_SYN selects the per-client event-type bitmap. No device-wide state is changed.
bool filterEvents(int fd)
{
    const auto setMask = [fd](unsigned type, unsigned long bits) {
        input_mask mask{type, sizeof(bits), reinterpret_cast<quintptr>(&bits)};
        if (ioctl(fd, EVIOCSMASK, &mask) == 0)
            return true;
        // Pre-mask kernels: the decoder still discards all non-LED/non-sync events.
        return errno == EINVAL || errno == ENOTTY;
    };
    return setMask(EV_SYN, (1UL << EV_SYN) | (1UL << EV_LED)) && setMask(EV_LED, Keyboard::lockMask);
}

bool mayHaveLockLeds(udev_device *entry)
{
    auto *parent = udev_device_get_parent(entry);
    const char *hint = parent ? udev_device_get_sysattr_value(parent, "capabilities/led") : nullptr;
    if (!hint)
        return true;
    // sysfs lists bitmap words high to low. An absent/invalid hint is not authoritative.
    const auto words = QByteArray(hint).simplified();
    bool ok = false;
    const auto bits = words.mid(words.lastIndexOf(' ') + 1).toULongLong(&ok, 16);
    return !ok || (bits & Keyboard::lockMask);
}

class Keyboards {
  public:
    ~Keyboards() { clear(); }

    bool rescan(udev *context, bool watch)
    {
        // Reopening on udev changes also rechecks access and handles reused event paths.
        clear();
        std::unique_ptr<udev_enumerate, decltype(&udev_enumerate_unref)> scan(udev_enumerate_new(context),
                                                                              udev_enumerate_unref);
        if (!scan || udev_enumerate_add_match_subsystem(scan.get(), "input") < 0 ||
            udev_enumerate_add_match_sysname(scan.get(), "event*") < 0 ||
            udev_enumerate_add_match_property(scan.get(), "ID_INPUT_KEYBOARD", "1") < 0 ||
            udev_enumerate_scan_devices(scan.get()) < 0)
            return false;

        udev_list_entry *item;
        udev_list_entry_foreach(item, udev_enumerate_get_list_entry(scan.get()))
        {
            const char *name = udev_list_entry_get_name(item);
            std::unique_ptr<udev_device, decltype(&udev_device_unref)> entry(
                udev_device_new_from_syspath(context, name), udev_device_unref);
            if (!entry) {
                leds.unavailable(QString::fromUtf8(name), QString::fromLocal8Bit(strerror(errno)));
                continue;
            }
            const char *node = udev_device_get_devnode(entry.get());
            if (node && mayHaveLockLeds(entry.get()))
                add(node, watch);
        }
        return true;
    }

    void readDevice(int fd, short revents)
    {
        const auto path = devices.value(fd);
        if (revents & (POLLERR | POLLHUP | POLLNVAL)) {
            remove(fd, path, ENODEV);
            return;
        }
        input_event events[64];
        const auto size = ::read(fd, events, sizeof(events));
        if (size < 0 && (errno == EAGAIN || errno == EINTR))
            return;
        if (size <= 0 || size % sizeof(input_event)) {
            remove(fd, path, size < 0 ? errno : EIO);
            return;
        }
        for (size_t i = 0; i < size_t(size) / sizeof(input_event); ++i) {
            if (leds.consume(path, events[i])) {
                // The authoritative state supersedes the rest of this already-read batch.
                if (!snapshot(fd, path))
                    remove(fd, path, errno);
                break;
            }
        }
    }

    Keyboard::Leds leds;
    QMap<int, QString> devices;

  private:
    void clear()
    {
        for (int fd : devices.keys())
            ::close(fd);
        devices.clear();
        leds = {};
    }

    bool snapshot(int fd, const QString &path)
    {
        unsigned long bits = 0;
        if (ioctl(fd, EVIOCGLED(sizeof(bits)), &bits) < 0)
            return false;
        leds.snapshot(path, bits);
        return true;
    }

    void add(const char *node, bool watch)
    {
        const auto path = QString::fromUtf8(node);
        const int fd = ::open(node, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) {
            leds.unavailable(path, QString::fromLocal8Bit(strerror(errno)));
            return;
        }
        auto guard = qScopeGuard([fd] { ::close(fd); });
        unsigned long capabilities = 0;
        if (ioctl(fd, EVIOCGBIT(EV_LED, sizeof(capabilities)), &capabilities) < 0) {
            leds.unavailable(path, QString::fromLocal8Bit(strerror(errno)));
            return;
        }
        if (!(capabilities & Keyboard::lockMask))
            return;
        if ((watch && !filterEvents(fd)) || !snapshot(fd, path)) {
            leds.unavailable(path, QString::fromLocal8Bit(strerror(errno)));
            return;
        }
        if (watch) {
            devices.insert(fd, path);
            guard.dismiss();
        }
    }

    void remove(int fd, const QString &path, int error)
    {
        leds.unavailable(path, QString::fromLocal8Bit(strerror(error)));
        devices.remove(fd);
        ::close(fd);
    }
};

bool output(const QJsonObject &value, bool json)
{
    if (value.isEmpty())
        return true;
    const bool ok = value.value("ok").toBool();
    const auto line = json ? QJsonDocument(value).toJson(QJsonDocument::Compact)
                      : ok ? QByteArray("Keyboard LEDs available")
                           : value.value("error").toObject().value("message").toString().toUtf8();
    FILE *stream = json || ok ? stdout : stderr;
    return std::fprintf(stream, "%s\n", line.constData()) >= 0 && std::fflush(stream) == 0;
}

int run(bool watch, bool json)
{
    const auto fail = [=](const QString &message) {
        output(Keyboard::failure(watch, "keyboard_monitor_failed", message), json);
        return stateFailure;
    };
    std::unique_ptr<udev, decltype(&udev_unref)> context(udev_new(), udev_unref);
    if (!context)
        return fail("Cannot initialize udev");
    std::unique_ptr<udev_monitor, decltype(&udev_monitor_unref)> monitor(nullptr, udev_monitor_unref);
    int monitorFd = -1;
    if (watch) {
        // Subscribe first so a hotplug during enumeration always schedules a fresh baseline.
        monitor.reset(udev_monitor_new_from_netlink(context.get(), "udev"));
        if (!monitor ||
            udev_monitor_filter_add_match_subsystem_devtype(monitor.get(), "input", nullptr) < 0 ||
            udev_monitor_enable_receiving(monitor.get()) < 0 ||
            (monitorFd = udev_monitor_get_fd(monitor.get())) < 0)
            return fail("Cannot monitor input devices");
    }
    Keyboards keyboards;
    if (!keyboards.rescan(context.get(), watch))
        return fail("Cannot enumerate keyboard LED devices");
    if (!watch) {
        const auto value = keyboards.leds.status();
        output(value, json);
        return value.value("ok").toBool() ? 0 : stateFailure;
    }

    while (output(keyboards.leds.nextEvent(), true)) {
        std::vector<pollfd> fds{{monitorFd, POLLIN, 0}, {STDOUT_FILENO, 0, 0}};
        for (int fd : keyboards.devices.keys())
            fds.push_back({fd, POLLIN, 0});
        if (::poll(fds.data(), fds.size(), -1) < 0) {
            if (errno == EINTR)
                continue;
            return fail(QString::fromLocal8Bit(strerror(errno)));
        }
        if (fds[1].revents)
            return 0;
        if (fds[0].revents & (POLLERR | POLLHUP | POLLNVAL))
            return fail("Input device monitor disconnected");
        if (fds[0].revents & POLLIN) {
            while (auto *device = udev_monitor_receive_device(monitor.get()))
                udev_device_unref(device);
            if (!keyboards.rescan(context.get(), true))
                return fail("Cannot enumerate keyboard LED devices");
            continue;
        }
        for (size_t i = 2; i < fds.size(); ++i) {
            if (fds[i].revents)
                keyboards.readDevice(fds[i].fd, fds[i].revents);
        }
    }
    return errno == EPIPE ? 0 : stateFailure;
}

} // namespace

int main(int argc, char **argv)
{
    using namespace std::string_view_literals;
    constexpr auto usage = "Usage: clavis-keyboard status [--format json | --json]\n"
                           "       clavis-keyboard watch [--format jsonl]\n";
    if (argc == 2 && (argv[1] == "--help"sv || argv[1] == "-h"sv)) {
        std::fputs(usage, stdout);
        return 0;
    }
    const bool watch = argc >= 2 && argv[1] == "watch"sv;
    const bool status = argc >= 2 && argv[1] == "status"sv;
    const bool format = (argc == 4 && argv[2] == "--format"sv && argv[3] == (watch ? "jsonl"sv : "json"sv)) ||
                        (argc == 3 && (argv[2] == (watch ? "--format=jsonl"sv : "--format=json"sv) ||
                                       (status && argv[2] == "--json"sv)));
    if ((!watch && !status) || (argc != 2 && !format)) {
        std::fputs(usage, stderr);
        return 2;
    }
    std::signal(SIGPIPE, SIG_IGN);
    std::signal(SIGINT, [](int) { _exit(130); });
    return run(watch, watch || format);
}

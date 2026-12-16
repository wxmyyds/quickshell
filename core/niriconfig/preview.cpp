#include "config.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QLocalServer>
#include <QLocalSocket>
#include <QRectF>
#include <QTemporaryDir>
#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <cstring>
#include <memory>
#include <optional>
#include <thread>
#include <utility>
#include <fcntl.h>
#include <poll.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

namespace Clavis::NiriConfig {
namespace {
using Clock = std::chrono::steady_clock;
using namespace std::chrono_literals;

struct Descriptor {
    explicit Descriptor(int fd) : fd(fd) {}
    Descriptor(const Descriptor &) = delete;
    Descriptor &operator=(const Descriptor &) = delete;
    ~Descriptor()
    {
        if (fd >= 0)
            ::close(fd);
    }
    int fd;
};

[[noreturn]] void systemError() { fail(QString::fromLocal8Bit(std::strerror(errno))); }

QString runtimePath()
{
    return QDir(qEnvironmentVariable("XDG_RUNTIME_DIR", QDir::tempPath())).absolutePath();
}

QString directoryFor(const QString &token)
{
    if (!token.startsWith("clavis-display-") || token.contains('/') || token.contains(QChar::Null))
        fail("Invalid preview token");
    const auto directory = runtimePath() + '/' + token;
    struct stat info{};
    if (::lstat(QFile::encodeName(directory).constData(), &info) < 0)
        systemError();
    if (!S_ISDIR(info.st_mode) || info.st_uid != getuid() || (info.st_mode & 0077))
        fail("Unsafe preview directory");
    return directory;
}

void publish(const QString &directory, const Object &state)
{
    replaceFile(directory + "/status.json",
                QString::fromUtf8(QJsonDocument(state).toJson(QJsonDocument::Compact)));
}

void sendLine(QLocalSocket &socket, const QString &path, QByteArray line, int timeout)
{
    socket.connectToServer(path);
    if (!socket.waitForConnected(timeout))
        fail(socket.errorString());
    line.append('\n');
    if (socket.write(line) != line.size())
        fail(socket.errorString());
    while (socket.bytesToWrite() > 0) {
        if (!socket.waitForBytesWritten(timeout))
            fail(socket.errorString());
    }
}

QJsonValue ipc(const QByteArray &request)
{
    const auto path = qEnvironmentVariable("NIRI_SOCKET");
    if (path.isEmpty())
        fail("'NIRI_SOCKET'");
    QLocalSocket socket;
    constexpr int maxReply = 8 * 1024 * 1024;
    socket.setReadBufferSize(maxReply + 1);
    sendLine(socket, path, request, 2000);
    const auto end = Clock::now() + 2s;
    while (!socket.canReadLine()) {
        if (socket.bytesAvailable() > maxReply)
            fail("Niri reply exceeds size limit");
        const auto remaining = std::chrono::ceil<std::chrono::milliseconds>(end - Clock::now()).count();
        if (remaining <= 0)
            fail("timed out");
        if (!socket.waitForReadyRead(static_cast<int>(remaining)) && !socket.canReadLine()) {
            if (socket.state() == QLocalSocket::UnconnectedState)
                fail("Niri disconnected before replying");
            fail(socket.errorString());
        }
    }
    if (socket.bytesAvailable() > maxReply)
        fail("Niri reply exceeds size limit");
    const auto response = QJsonDocument::fromJson(socket.readLine()).object();
    if (response.contains("Err"))
        fail(response.value("Err").toString());
    if (!response.contains("Ok"))
        fail("Invalid Niri reply");
    return response.value("Ok");
}

Object outputs()
{
    auto result = ipc("\"Outputs\"");
    if (result.toObject().contains("Outputs"))
        result = result.toObject().value("Outputs");
    if (!result.isObject())
        fail("Invalid Niri reply");
    Object live;
    const auto rows = result.toObject();
    for (auto it = rows.begin(); it != rows.end(); ++it) {
        if (!it.value().isObject())
            fail("Invalid Niri reply");
        auto data = it.value().toObject();
        data.insert("name", it.key());
        live.insert(it.key(), data);
    }
    return live;
}

void command(const QString &name, const QJsonValue &action)
{
    const Object request{{"Output", Object{{"output", name}, {"action", action}}}};
    ipc(QJsonDocument(request).toJson(QJsonDocument::Compact));
}

void reload() { ipc(R"({"Action":{"LoadConfigFile":{"path":null}}})"); }

bool present(const QJsonValue &value) { return !value.isUndefined() && !value.isNull(); }
bool enabled(const Object &settings) { return settings.value("enabled").toBool(true); }

const QMap<QString, QString> transforms{{"normal", "Normal"},
                                        {"flipped", "Flipped"},
                                        {"flipped-90", "Flipped90"},
                                        {"flipped-180", "Flipped180"},
                                        {"flipped-270", "Flipped270"}};

Object liveSettings(const Object &data)
{
    const auto current = data.value("current_mode");
    Object result{{"enabled", present(current)}};
    const auto modes = data.value("modes").toArray();
    const auto index = current.toInt(-1);
    if (index >= 0 && index < modes.size()) {
        const auto mode = modes.at(index).toObject();
        result.insert("mode", QString("%1x%2@%3")
                                  .arg(mode.value("width").toInt())
                                  .arg(mode.value("height").toInt())
                                  .arg(mode.value("refresh_rate").toDouble() / 1000, 0, 'f', 3));
    }
    const auto logical = data.value("logical").toObject();
    if (!logical.isEmpty()) {
        const auto transform = logical.value("transform").toString();
        result.insert("transform", transforms.key(transform, transform));
        result.insert("position", Object{{"x", logical.value("x")}, {"y", logical.value("y")}});
        result.insert("scale", logical.value("scale"));
    }
    return result;
}

Object parseMode(const QString &mode)
{
    const auto parts = mode.split('@');
    const auto size = parts.first().split('x');
    bool w = false, h = false, valid = true;
    const int width = size.value(0).toInt(&w), height = size.value(1).toInt(&h);
    QJsonValue refresh;
    if (parts.size() > 1)
        refresh = parts.at(1).toDouble(&valid);
    if (size.size() != 2 || !w || !h || !valid || !std::isfinite(refresh.toDouble()))
        fail("Invalid output mode");
    return {{"width", width}, {"height", height}, {"refresh", refresh}};
}

double roundedScale(const Object &settings)
{
    return std::floor(settings.value("scale").toDouble(1) * 120 + 0.5) / 120;
}

void checkMode(const Object &settings, const Object &data)
{
    const auto mode = settings.value("mode").toString();
    if (mode.isEmpty())
        fail("Select an available display mode");
    const auto wanted = parseMode(mode);
    const auto refresh = wanted.value("refresh");
    const auto modes = data.value("modes").toArray();
    if (std::none_of(modes.begin(), modes.end(), [&](const QJsonValue &value) {
            const auto row = value.toObject();
            return row.value("width") == wanted.value("width") &&
                   row.value("height") == wanted.value("height") &&
                   (refresh.isNull() ||
                    row.value("refresh_rate").toDouble() == std::nearbyint(refresh.toDouble() * 1000));
        }))
        fail("The selected mode is no longer available");
    if (settings.value("vrr").toString("off") != "off" && !data.value("vrr_supported").toBool())
        fail("Variable refresh rate is not supported");
}

void checkLayout(const Object &layout)
{
    bool usable = false;
    QList<QRectF> rectangles;
    for (const auto &value : layout) {
        const auto settings = value.toObject();
        if (!enabled(settings))
            continue;
        usable = true;
        const auto pos = settings.value("position").toObject();
        const auto mode = settings.value("mode").toString();
        if (pos.isEmpty() || mode.isEmpty())
            continue;
        const auto size = parseMode(mode);
        int width = size.value("width").toInt(), height = size.value("height").toInt();
        const auto transform = settings.value("transform").toString();
        if (transform == "90" || transform == "270" || transform == "flipped-90" ||
            transform == "flipped-270")
            std::swap(width, height);
        const double scale = roundedScale(settings);
        const QRectF rect(pos.value("x").toDouble(), pos.value("y").toDouble(), std::ceil(width / scale),
                          std::ceil(height / scale));
        for (const auto &other : std::as_const(rectangles)) {
            if (rect.intersects(other))
                fail("Display rectangles overlap; adjust their logical positions");
        }
        rectangles.append(rect);
    }
    if (!usable)
        fail("At least one connected display must remain enabled");
}

Object positionAction(const QJsonValue &position) { return {{"Position", Object{{"position", position}}}}; }

Array actions(const Object &settings, bool reset = false)
{
    Array result;
    const auto mode = settings.value("mode").toString();
    const auto scale = settings.value("scale");
    const auto transform = settings.value("transform").toString("normal");
    const auto position = settings.value("position").toObject();
    const auto vrr = settings.value("vrr").toString("off");
    const auto specific = [](const QJsonValue &value) -> QJsonValue {
        if (!present(value))
            return "Automatic";
        return Object{{"Specific", value}};
    };
    if (!mode.isEmpty() || reset)
        result.append(Object{
            {"Mode",
             Object{{"mode", specific(mode.isEmpty() ? QJsonValue() : QJsonValue(parseMode(mode)))}}}});
    if (present(scale) || reset)
        result.append(Object{{"Scale", Object{{"scale", specific(scale)}}}});
    if (present(settings.value("transform")) || reset)
        result.append(Object{{"Transform", Object{{"transform", transforms.value(transform, transform)}}}});
    if (!position.isEmpty() || reset)
        result.append(positionAction(specific(position.isEmpty() ? QJsonValue() : QJsonValue(position))));
    if (present(settings.value("vrr")) || reset) {
        const Object policy{{"vrr", vrr != "off"}, {"on_demand", vrr == "on-demand"}};
        result.append(Object{{"Vrr", Object{{"vrr", policy}}}});
    }
    return result;
}

bool verified(const Object &settings, const Object &data, bool position)
{
    const auto actual = liveSettings(data);
    if (enabled(settings) != enabled(actual))
        return false;
    if (!enabled(actual))
        return true;
    const auto mode = settings.value("mode").toString();
    const auto reported = actual.value("mode").toString();
    if (!mode.isEmpty() && mode != reported) {
        if (reported.isEmpty() || mode.contains('@') ||
            parseMode(mode) != parseMode(reported.section('@', 0, 0)))
            return false;
    }
    if (present(settings.value("transform")) && settings.value("transform") != actual.value("transform"))
        return false;
    if (present(settings.value("scale")) &&
        std::abs(roundedScale(settings) - actual.value("scale").toDouble()) > 0.0001)
        return false;
    if (position && present(settings.value("position")) &&
        settings.value("position") != actual.value("position"))
        return false;
    const auto vrr = settings.value("vrr").toString();
    const bool running = data.value("vrr_enabled").toBool();
    return !(vrr == "off" && running) && !(vrr == "on" && !running);
}

Object savedRow(const Array &rows, const Object &data)
{
    for (const auto &value : rows) {
        const auto row = value.toObject();
        if (matches(row.value("identifier").toString(), data))
            return row;
    }
    return {};
}

int openParent(pid_t parent)
{
#ifdef SYS_pidfd_open
    return static_cast<int>(::syscall(SYS_pidfd_open, parent, 0));
#else
    (void)parent;
    return -1;
#endif
}

struct Preview {
    const Object &request;
    const QString &directory;
    const pid_t parent;
    const Descriptor parentFd;
    Clock::time_point deadline = Clock::now() + 25s;
    Clock::time_point recoveryDeadline = Clock::now() + 45s;
    const Object original = outputs();
    const QString main = mainPath(request);
    const QString path = fragmentPath(main, "outputs");
    Graph graph{main};
    QString previous, candidate;
    Array originalRows;
    QStringList names;
    QMap<QString, Object> desired, before;
    bool changed = false, published = false;

    Preview(const Object &request, const QString &directory, pid_t parent)
        : request(request), directory(directory), parent(parent), parentFd(openParent(parent))
    {
        if (request.value("revision").toString() != graph.revision())
            fail("Configuration changed externally; reload before applying");
        const auto key = pathKey(path);
        if (!graph.references.contains(key))
            fail("Connect the outputs fragment first");
        safeTarget(path);
        previous = readText(path);
        candidate = editOutputs(graph, key, request);
        Graph(main, {}, {{key, candidate}}).validate();
        graph.unchanged();
        originalRows = inspectOutputs(graph, key);
        Object layout;
        for (auto it = original.begin(); it != original.end(); ++it)
            layout.insert(it.key(), liveSettings(it.value().toObject()));
        for (const auto &value : request.value("outputs").toArray()) {
            const auto patch = value.toObject();
            if (patch.value("delete").toBool())
                continue;
            const auto identifier = patch.value("identifier").toString();
            const auto expected = patch.value("identity").toObject();
            QString name;
            for (auto it = original.begin(); it != original.end(); ++it) {
                if (!matches(identifier, it.value().toObject()))
                    continue;
                if (!name.isEmpty())
                    fail("Ambiguous display identity; use its current connector");
                name = it.key();
            }
            if (name.isEmpty()) {
                if (!expected.isEmpty())
                    fail("A display was disconnected; reload before applying");
                continue; // Persist disconnected settings without issuing live requests.
            }
            const auto data = original.value(name).toObject();
            if (!expected.isEmpty() && identity(expected) != identity(data))
                fail("The display connected to this output changed; reload before applying");
            const auto settings = patch.value("settings").toObject();
            if (enabled(settings))
                checkMode(settings, data);
            if (!desired.contains(name))
                names.append(name);
            desired.insert(name, settings);
            layout.insert(name, settings);
            auto prior = liveSettings(data);
            // Live VRR cannot distinguish disabled from an idle on-demand policy.
            const auto row = savedRow(originalRows, data);
            prior.insert("vrr", row.isEmpty()
                                    ? (data.value("vrr_enabled").toBool() ? QString("on") : QString("off"))
                                    : row.value("settings").toObject().value("vrr").toString("off"));
            before.insert(name, prior);
        }
        checkLayout(layout);
    }

    bool connected(const Object &live, const QString &name) const
    {
        return live.contains(name) &&
               identity(live.value(name).toObject()) == identity(original.value(name).toObject());
    }

    void checkRecoveryDeadline() const
    {
        if (Clock::now() >= recoveryDeadline)
            fail("The display transaction exceeded its recovery deadline");
    }

    Object check() const
    {
        checkRecoveryDeadline();
        if (Clock::now() >= deadline)
            fail("Display preview timed out");
        pollfd state{parentFd.fd, POLLIN, 0};
        if (parentFd.fd >= 0 ? ::poll(&state, 1, 0) > 0 : !QFileInfo::exists(QString("/proc/%1").arg(parent)))
            fail("The shell exited");
        graph.unchanged();
        const auto live = outputs();
        checkRecoveryDeadline();
        if (live.size() != original.size() ||
            std::any_of(original.begin(), original.end(), [&](const QJsonValue &value) {
                return !connected(live, value.toObject().value("name").toString());
            }))
            fail("Connected displays changed during preview");
        return live;
    }

    void send(const QString &name, const QJsonValue &action)
    {
        check();
        changed = true;
        command(name, action);
    }

    void wait(bool positions = true) const
    {
        const auto end = std::min(deadline, Clock::now() + 7s);
        while (Clock::now() < end) {
            const auto live = check();
            if (std::all_of(names.begin(), names.end(), [&](const QString &name) {
                    const auto settings = desired.value(name);
                    return (!positions && !enabled(settings)) ||
                           verified(settings, live.value(name).toObject(), positions);
                }))
                return;
            std::this_thread::sleep_for(150ms);
        }
        fail("The compositor did not report the requested output state");
    }

    void apply()
    {
        publish(directory, {{"schemaVersion", 1}, {"phase", "applying"}, {"error", ""}});
        for (const auto &name : std::as_const(names)) {
            const auto settings = desired.value(name);
            if (!enabled(settings))
                continue;
            send(name, "On");
            for (const auto &action : actions(settings))
                send(name, action);
        }
        // Verify alternatives before disabling anything. Disabling may move the surviving outputs.
        wait(false);
        for (const auto &name : std::as_const(names)) {
            if (!enabled(desired.value(name)))
                send(name, "Off");
        }
        for (const auto &name : std::as_const(names)) {
            const auto settings = desired.value(name);
            if (enabled(settings) && !settings.value("position").toObject().isEmpty())
                send(name, positionAction(Object{{"Specific", settings.value("position")}}));
        }
        wait();
    }

    void keep()
    {
        recoveryDeadline = Clock::now() + 45s;
        check();
        publish(directory, {{"schemaVersion", 1}, {"phase", "saving"}, {"error", ""}});
        auto save = request;
        save.insert("operation", "save");
        save.insert("feature", "outputs");
        save.insert("main", main);
        // A rejected write must not trigger a rollback of someone else's edit.
        const auto result = mutate(save, &published);
        checkRecoveryDeadline();
        if (!result.value("error").toString().isEmpty())
            fail(result.value("error").toString());
        if (result.value("diagnostics").toObject().value("invalid").toBool())
            fail("Saved configuration did not validate");
        graph = Graph(main);
        if (graph.files.value(pathKey(path)) != candidate ||
            graph.revision() != result.value("revision").toString())
            fail("Configuration changed externally after saving");
        deadline = Clock::now() + 8s;
        reload();
        std::this_thread::sleep_for(300ms);
        wait();
    }

    Array restore() const
    {
        Array errors;
        if (published) {
            try {
                restoreOutputPublication(main, candidate, previous);
                reload();
            } catch (const std::exception &error) {
                errors.append(QString::fromUtf8(error.what()));
            }
        }
        if (!changed)
            return errors;
        try {
            const auto live = outputs();
            auto restore = before;
            QSet<QString> reset;
            try {
                const auto rows = inspectOutputs(Graph(main), pathKey(path));
                for (const auto &name : names) {
                    const auto data = original.value(name).toObject();
                    const auto current = savedRow(rows, data).value("settings").toObject();
                    if (current != savedRow(originalRows, data).value("settings").toObject()) {
                        // New external preferences supersede the transient pre-preview snapshot.
                        restore.insert(name, current);
                        reset.insert(name);
                    }
                }
            } catch (const std::exception &error) {
                errors.append("Unable to read external output changes: " + QString::fromUtf8(error.what()));
            }
            QSet<QString> restored;
            for (const auto &name : names) {
                const auto settings = restore.value(name);
                if (!connected(live, name) || !enabled(settings))
                    continue;
                try {
                    command(name, "On");
                    for (const auto &action : actions(settings, reset.contains(name)))
                        command(name, action);
                    restored.insert(name);
                } catch (const std::exception &error) {
                    errors.append(QString::fromUtf8(error.what()));
                }
            }
            const auto fresh = outputs();
            // An unchanged active panel also counts when reverting a newly enabled secondary panel.
            bool safe = false;
            for (auto it = fresh.constBegin(); it != fresh.constEnd(); ++it) {
                const auto &name = it.key();
                if ((!restore.contains(name) || restored.contains(name)) && connected(fresh, name) &&
                    present(it.value().toObject().value("current_mode"))) {
                    safe = true;
                    break;
                }
            }
            if (safe) {
                for (const auto &name : names) {
                    if (connected(live, name) && connected(fresh, name) && !enabled(restore.value(name)))
                        command(name, "Off");
                }
            }
        } catch (const std::exception &error) {
            errors.append(QString::fromUtf8(error.what()));
        }
        return errors;
    }

    void confirm(QLocalServer &control)
    {
        deadline = Clock::now() + 10s;
        int previousRemaining = -1;
        for (;;) {
            const int remaining = std::max(
                0,
                static_cast<int>(std::chrono::ceil<std::chrono::seconds>(deadline - Clock::now()).count()));
            if (remaining != previousRemaining) {
                publish(
                    directory,
                    {{"schemaVersion", 1}, {"phase", "confirming"}, {"error", ""}, {"remaining", remaining}});
                previousRemaining = remaining;
            }
            check();
            bool timedOut = false;
            if (!control.waitForNewConnection(250, &timedOut)) {
                if (timedOut)
                    continue;
                fail(control.errorString());
            }
            std::unique_ptr<QLocalSocket> peer(control.nextPendingConnection());
            if (!peer)
                continue;
            if (!peer->bytesAvailable() && !peer->waitForReadyRead(1000) && !peer->bytesAvailable())
                fail(peer->errorString());
            const auto operation = peer->read(64).trimmed();
            peer.reset();
            if (operation == "keep") {
                keep();
                return;
            }
            if (operation == "revert")
                fail("Changes reverted");
        }
    }
};

void guard(const Object &request, const QString &directory, pid_t parent, int lock)
{
    Object final;
    QLocalServer control;
    std::optional<Preview> preview;
    try {
        control.setMaxPendingConnections(2);
        if (!control.listen(directory + "/control"))
            fail(control.errorString());
        preview.emplace(request, directory, parent);
        preview->apply();
        preview->confirm(control);
        final = {{"schemaVersion", 1}, {"phase", "kept"}, {"error", ""}};
    } catch (const std::exception &error) {
        final = {{"schemaVersion", 1},
                 {"phase", "reverted"},
                 {"error", QString::fromUtf8(error.what())},
                 {"restoreErrors", preview ? preview->restore() : Array{}}};
    }
    // Cleanup and a new preview are both legal as soon as the terminal phase is visible.
    control.close();
    ::close(lock);
    publish(directory, final);
}

Object start(const Object &request)
{
    const auto parent = ::getppid();
    const auto runtime = runtimePath();
    const auto path = runtime + QString("/clavis-display-preview-%1.lock").arg(::getuid());
    Descriptor lock(
        ::open(QFile::encodeName(path).constData(), O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600));
    if (lock.fd < 0)
        systemError();
    // Closed standard streams must not let dup2 below replace the inherited lock.
    if (lock.fd <= STDERR_FILENO) {
        const int duplicate = ::fcntl(lock.fd, F_DUPFD_CLOEXEC, STDERR_FILENO + 1);
        if (duplicate < 0)
            systemError();
        ::close(lock.fd);
        lock.fd = duplicate;
    }
    struct stat info{};
    if (::fstat(lock.fd, &info) < 0 || info.st_uid != ::getuid() || !S_ISREG(info.st_mode) ||
        info.st_nlink != 1)
        fail("Unsafe preview lock");
    if (::flock(lock.fd, LOCK_EX | LOCK_NB) < 0) {
        if (errno == EWOULDBLOCK)
            fail("Another display preview is still active");
        systemError();
    }
    QTemporaryDir directory(runtime + "/clavis-display-XXXXXX");
    if (!directory.isValid())
        fail(directory.errorString());
    const auto dir = directory.path();
    publish(dir, {{"schemaVersion", 1}, {"phase", "validating"}});
    Descriptor null(::open("/dev/null", O_RDWR | O_CLOEXEC));
    if (null.fd < 0)
        systemError();
    // This single-threaded CLI forks before starting any Qt processes or socket activity.
    // The guard keeps the same open lock description but none of the shell's standard streams.
    const auto pid = ::fork();
    if (pid < 0)
        systemError();
    if (pid == 0) {
        if (::setsid() < 0 || ::dup2(null.fd, 0) < 0 || ::dup2(null.fd, 1) < 0 || ::dup2(null.fd, 2) < 0)
            ::_exit(1);
        if (null.fd > STDERR_FILENO)
            ::close(null.fd);
        try {
            guard(request, dir, parent, lock.fd);
            ::_exit(0);
        } catch (...) {
            ::_exit(1);
        }
    }
    directory.setAutoRemove(false);
    return {{"schemaVersion", 1}, {"token", QFileInfo(dir).fileName()}, {"statusPath", dir + "/status.json"}};
}
} // namespace

Object preview(const Object &request)
{
    const auto operation = request.value("operation").toString();
    if (operation == "start")
        return start(request);
    const auto directory = directoryFor(request.value("token").toString());
    if (operation == "keep" || operation == "revert") {
        QLocalSocket peer;
        sendLine(peer, directory + "/control", operation.toUtf8(), 1000);
        return {{"schemaVersion", 1}};
    }
    if (operation == "status" || operation == "cleanup") {
        const auto path = directory + "/status.json";
        const auto state = QJsonDocument::fromJson(readText(path).toUtf8()).object();
        if (state.isEmpty())
            fail("Invalid preview status");
        if (operation == "status")
            return state;
        const auto phase = state.value("phase").toString();
        if (phase != "kept" && phase != "reverted")
            fail("Preview is still active");
        if (::unlink(QFile::encodeName(path).constData()) < 0 ||
            ::rmdir(QFile::encodeName(directory).constData()) < 0)
            systemError();
        return {{"schemaVersion", 1}};
    }
    fail("Unknown preview operation");
}
} // namespace Clavis::NiriConfig

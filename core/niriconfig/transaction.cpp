#include "config.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QTemporaryFile>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

namespace Clavis::NiriConfig {
namespace {
class ConfigurationLock {
    QFile lock;

  public:
    ConfigurationLock(const QString &main, bool nonblocking)
    {
        const auto key = QCryptographicHash::hash(main.toUtf8(), QCryptographicHash::Sha256).toHex().left(20);
        const auto runtime = qEnvironmentVariable("XDG_RUNTIME_DIR", QDir::tempPath());
        const auto path = QDir(runtime).filePath(
            QStringLiteral("clavis-niri-%1-%2.lock").arg(getuid()).arg(QString::fromLatin1(key)));
        const int fd =
            ::open(QFile::encodeName(path).constData(), O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
        if (fd < 0)
            fail(path + ": " + QString::fromLocal8Bit(strerror(errno)));
        if (!lock.open(fd, QIODevice::ReadWrite, QFileDevice::AutoCloseHandle)) {
            ::close(fd);
            fail(lock.errorString());
        }
        struct stat info{};
        if (fstat(fd, &info) || !S_ISREG(info.st_mode) || info.st_uid != getuid() || info.st_nlink != 1)
            fail("Unsafe configuration lock file");
        if (flock(fd, LOCK_EX | (nonblocking ? LOCK_NB : 0)))
            fail("Cannot lock configuration: " + QString::fromLocal8Bit(strerror(errno)));
    }
};

void writeContents(QFileDevice &file, const QString &text)
{
    const auto bytes = text.toUtf8();
    if (file.write(bytes) != bytes.size() || !file.flush())
        fail(file.fileName() + ": " + file.errorString());
    if (fsync(file.handle()) != 0)
        fail(file.fileName() + ": " + QString::fromLocal8Bit(strerror(errno)));
}

void backup(const QString &main, const QString &text)
{
    QTemporaryFile file(main + ".clavis-backup-XXXXXX");
    if (!file.open())
        fail(file.errorString());
    writeContents(file, text);
    // On Linux QTemporaryFile can be unnamed until fileName() materializes the link.
    if (file.fileName().isEmpty())
        fail("Cannot create a backup for " + main + ": " + file.errorString());
    file.setAutoRemove(false);
}

QString edit(const Graph &graph, const QString &path, const QString &previous, const Object &request)
{
    const auto feature = request.value("feature").toString();
    if (feature == "hot-corners" && !previous.isNull())
        return editHotCorners(previous);
    if (request.value("operation") == "setup")
        return previous.isNull() ? initial(feature, request) : previous;
    if (feature == "outputs")
        return editOutputs(graph, path, request);
    if (feature == "binds")
        return editBindings(graph, path, request);
    if (feature == "minimize-animation")
        return editMinimizeAnimation(previous, request);
    return initial(feature, request);
}

bool publish(const Object &request, const QString &main, const QString &feature, bool setup)
{
    const auto path = fragmentPath(main, feature);
    ConfigurationLock lock(main, feature == "outputs" && !setup);
    safeTarget(main);
    safeTarget(path, setup);
    const Graph graph(main, {path});
    const auto revision = request.value("revision");
    if (!revision.isUndefined() && revision != "" && revision != graph.revision())
        fail("Configuration changed externally; reload before saving");
    const bool included = graph.references.contains(path);
    if (!setup && !included)
        fail("Fragment is not connected; use Set up");
    const auto previous = included ? graph.files.value(path) : readOptional(path);
    if (!included && !previous.isNull())
        parse(previous);
    const auto candidate = edit(graph, path, previous, request);
    const auto original = graph.files.value(main);
    const bool connect = setup && !included;
    const auto updated =
        connect ? original + '\n' + render(Node("include", {"clavis/" + feature + ".kdl"})) : original;
    const Graph staged(main, {}, {{main, updated}, {path, candidate}});
    if (feature == "hot-corners") {
        const auto corners = hotCornersState(staged);
        if (!corners.value("disabled").toBool())
            fail(hotCornersConflictMessage(corners));
    }
    if (feature == "minimize-animation" && !setup &&
        minimizeAnimationState(staged).value("effect") != request.value("effect"))
        fail("Another configuration overrides the animation effect; move the Clavis animation include after "
             "it");
    try {
        staged.validate(request.value("niri").toString("niri"));
    } catch (const Rejected &) {
        // Binds are editable even when other bindings conflict. Status reports the rejection.
        if (feature != "binds")
            throw;
    }
    graph.unchanged();
    safeTarget(main);
    safeTarget(path, previous.isNull());
    const auto current = readOptional(path);
    if (current.isNull() != previous.isNull() || current != previous)
        fail("Managed fragment changed externally; reload before saving");
    if (connect)
        backup(main, original);
    const auto parent = QFileInfo(path).absolutePath();
    if (!QDir().mkpath(parent))
        fail("Cannot create configuration directory: " + parent);
    const bool changed = previous.isNull() || previous != candidate;
    if (changed)
        replaceFile(path, candidate);
    if (!connect)
        return changed;
    try {
        // The new fragment was not yet referenced. All old inputs must still match.
        graph.unchanged();
        safeTarget(main);
        safeTarget(path);
        if (readText(path) != candidate)
            fail("Managed fragment changed during setup; retry");
        replaceFile(main, updated);
    } catch (...) {
        if (changed && readOptional(path) == candidate) {
            safeTarget(path);
            if (previous.isNull()) {
                if (!QFile::remove(path))
                    fail("Cannot roll back new fragment: " + path);
            } else {
                replaceFile(path, previous);
            }
        }
        throw;
    }
    return changed;
}
} // namespace

void safeTarget(const QString &path, bool missing)
{
    for (QString current = path; current != "/"; current = QFileInfo(current).absolutePath()) {
        if (QFileInfo(current).isSymLink())
            fail("Symbolic links are read-only: " + current);
    }
    struct stat info{};
    const auto name = QFile::encodeName(path);
    if (::lstat(name.constData(), &info) == 0) {
        if (!S_ISREG(info.st_mode) || info.st_nlink != 1)
            fail("Special or hard-linked files are read-only: " + path);
        if (::access(name.constData(), W_OK) != 0)
            fail("Configuration is not writable: " + path);
    } else if (errno != ENOENT) {
        fail(path + ": " + QString::fromLocal8Bit(strerror(errno)));
    } else if (!missing) {
        fail("Managed fragment is missing; use Set up");
    }
    auto parent = QFileInfo(path).absolutePath();
    while (parent != "/" && !QFileInfo::exists(parent))
        parent = QFileInfo(parent).absolutePath();
    if (!QFileInfo(parent).isDir() || ::access(QFile::encodeName(parent).constData(), W_OK | X_OK) != 0)
        fail("Configuration directory is not writable: " + parent);
}

void replaceFile(const QString &path, const QString &text)
{
    safeTarget(path, true);
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly))
        fail(path + ": " + file.errorString());
    if (!QFileInfo::exists(path) && !file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner))
        fail(path + ": " + file.errorString());
    writeContents(file, text);
    if (!file.commit())
        fail(path + ": " + file.errorString());
}

void restoreOutputPublication(const QString &main, const QString &candidate, const QString &previous)
{
    ConfigurationLock lock(main, true);
    const auto path = fragmentPath(main, "outputs");
    safeTarget(path);
    if (readText(path) != candidate)
        fail("Output configuration changed externally; the preview will not overwrite it");
    replaceFile(path, previous);
}

Object mutate(const Object &request, bool *published)
{
    if (published)
        *published = false;
    const auto operation = request.value("operation").toString();
    if (!QStringList{"setup", "update", "save", "delete", "delete-group"}.contains(operation))
        fail("Unknown write operation");
    const auto feature = request.value("feature").toString();
    if (!features.contains(feature))
        fail("Unknown managed fragment");
    const auto main = mainPath(request);
    const bool changed = publish(request, main, feature, operation == "setup");
    if (published)
        *published = changed;
    return status({{"main", main}, {"niri", request.value("niri")}});
}
} // namespace Clavis::NiriConfig

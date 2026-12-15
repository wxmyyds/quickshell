#include "desktop_files.h"
#include <QDeadlineTimer>
#include <QDir>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QProcess>
#include <QPromise>
#include <QSet>
#include <QStandardPaths>
#include <QtConcurrentRun>
#include <algorithm>
#include <sys/stat.h>
#include <tuple>
#include <unistd.h>
#include <utility>

namespace {
constexpr int MaxCandidates = 400;
constexpr int MaxResults = 50;
constexpr int SearchTimeoutMs = 3000;
constexpr int MaxPathBytes = 65536;

QString fdProgram()
{
    const auto fd = QStandardPaths::findExecutable("fd");
    return fd.isEmpty() ? QStandardPaths::findExecutable("fdfind") : fd;
}

QVariantMap entryForPath(const QString &path, const QMimeDatabase &database)
{
    const auto bytes = path.toUtf8();
    struct stat info;
    if (::lstat(bytes.constData(), &info) != 0)
        return {};
    const bool link = S_ISLNK(info.st_mode);
    if (!link && !S_ISREG(info.st_mode) && !S_ISDIR(info.st_mode))
        return {};
    auto target = info;
    const bool exists = !link || ::stat(bytes.constData(), &target) == 0;
    const bool directory = exists && S_ISDIR(target.st_mode);
    const bool regular = exists && S_ISREG(target.st_mode);
    const QFileInfo file(path);
    const auto parent = file.path();
    const auto mime = directory ? QStringLiteral("inode/directory")
                                : database.mimeTypeForFile(file, QMimeDatabase::MatchExtension).name();
    const auto size = regular ? QVariant::fromValue(qint64(target.st_size)) : QVariant::fromValue(nullptr);
    return {{"name", file.fileName()},
            {"path", path},
            {"parentPath", parent},
            {"parentName", parent == "/" ? parent : QFileInfo(parent).fileName()},
            {"kind", link        ? "symlink"
                     : directory ? "directory"
                                 : "file"},
            {"mimeType", mime},
            {"extension", directory ? QString() : file.suffix().toLower()},
            {"size", size},
            {"modifiedTime", double(info.st_mtim.tv_sec) + double(info.st_mtim.tv_nsec) / 1e9},
            {"isDirectory", directory},
            {"isSymlink", link},
            {"isExecutable", regular && ::access(bytes.constData(), X_OK) == 0},
            {"icon", directory ? QStringLiteral("folder") : QString(mime).replace('/', '-')},
            {"targetAvailable", exists}};
}

struct Candidates {
    QSet<QString> paths;
    QByteArray pending;
    bool limited = false;

    bool consume(const QByteArray &chunk)
    {
        pending += chunk;
        qsizetype start = 0;
        for (;;) {
            const auto end = pending.indexOf('\0', start);
            if (end < 0)
                break;
            if (end - start > MaxPathBytes)
                return false;
            const auto raw = pending.mid(start, end - start);
            start = end + 1;
            if (!raw.startsWith('/') || !raw.isValidUtf8())
                continue;
            auto path = QString::fromUtf8(raw);
            // fd prints a trailing slash for directories. Keep symlinks intact.
            if (path.size() > 1 && path.endsWith('/'))
                path.chop(1);
            paths.insert(path);
            if (paths.size() >= MaxCandidates) {
                limited = true;
                return true;
            }
        }
        pending.remove(0, start);
        return pending.size() <= MaxPathBytes;
    }
};

bool collect(QPromise<QVariantMap> &promise, const QString &program, const QString &query, Candidates &out)
{
    QStringList args{"--fixed-strings", "--ignore-case",
                     "--absolute-path", "--print0",
                     "--color",         "never",
                     "--type",          "f",
                     "--type",          "d",
                     "--type",          "l"};
    if (query.contains('/'))
        args.append("--full-path");
    args << "--" << query << QDir::homePath();

    if (promise.isCanceled())
        return false;
    QProcess fd;
    fd.setStandardErrorFile(QProcess::nullDevice());
    fd.start(program, args, QIODevice::ReadOnly);
    QDeadlineTimer deadline(SearchTimeoutMs);
    if (!fd.waitForStarted(SearchTimeoutMs))
        return false;
    // Only the worker waits. Check cancellation even when fd has no matches to print.
    bool valid = true;
    while (fd.state() != QProcess::NotRunning && !promise.isCanceled() && !out.limited && valid) {
        if (deadline.hasExpired()) {
            out.limited = true;
            break;
        }
        fd.waitForReadyRead(40);
        valid = out.consume(fd.readAllStandardOutput());
    }
    if (fd.state() != QProcess::NotRunning) {
        fd.kill();
        fd.waitForFinished();
    }
    if (promise.isCanceled() || !valid)
        return false;
    if (out.limited)
        return true;
    return fd.exitStatus() == QProcess::NormalExit && fd.exitCode() == 0 && out.pending.isEmpty();
}

QVariantMap search(QPromise<QVariantMap> &promise, const QString &query)
{
    if (query.contains(QChar::Null) || !query.isValidUtf16())
        return {{"error", "invalid_search"}};
    Candidates candidates;
    if (!query.trimmed().isEmpty()) {
        const auto program = fdProgram();
        if (program.isEmpty())
            return {{"error", "fd_unavailable"}};
        if (!collect(promise, program, query, candidates))
            return {{"error", "file_search_failed"}};
    }
    const auto needle = query.toCaseFolded();
    using Rank = std::tuple<int, QString, QString, QString>;
    QList<Rank> ranked;
    for (const auto &path : std::as_const(candidates.paths)) {
        const auto name = QFileInfo(path).fileName().toCaseFolded();
        const int tier = name == needle ? 0 : name.startsWith(needle) ? 1 : name.contains(needle) ? 2 : 3;
        ranked.emplaceBack(tier, name, path.toCaseFolded(), path);
    }
    std::sort(ranked.begin(), ranked.end());
    QMimeDatabase database;
    QVariantList entries;
    for (const auto &candidate : std::as_const(ranked)) {
        if (promise.isCanceled())
            return {};
        const auto entry = entryForPath(std::get<3>(candidate), database);
        if (entry.isEmpty())
            continue;
        if (entries.size() == MaxResults) {
            candidates.limited = true;
            break;
        }
        entries.append(entry);
    }
    return {{"entries", entries}, {"limited", candidates.limited}};
}
} // namespace

QVariantMap DesktopFiles::fileStatus() const
{
    // Opening and the directory fallback use the linked GIO library, not the gio executable.
    return {{"canSearch", !fdProgram().isEmpty()}, {"canOpen", true}, {"canReveal", true}};
}

void DesktopFiles::cancelFileSearch()
{
    if (m_search) {
        m_search->cancel();
        m_search = nullptr;
    }
}

void DesktopFiles::searchFiles(const QString &query, int generation)
{
    cancelFileSearch();
    auto *watcher = new QFutureWatcher<QVariantMap>(this);
    m_search = watcher;
    connect(watcher, &QFutureWatcherBase::finished, this, [this, watcher, generation] {
        watcher->deleteLater();
        if (watcher != m_search)
            return;
        m_search = nullptr;
        emit fileSearchFinished(generation, watcher->result());
    });
    watcher->setFuture(QtConcurrent::run(
        [query](QPromise<QVariantMap> &promise) { promise.addResult(search(promise, query)); }));
}

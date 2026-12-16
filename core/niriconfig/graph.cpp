#include "config.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QProcess>
#include <QTemporaryDir>
#include <cerrno>
#include <cstring>
#include <filesystem>
#include <sys/stat.h>
#include <unistd.h>

namespace Clavis::NiriConfig {
namespace {
QString absolute(const QString &path, const QString &base)
{
    if (path.contains(QChar::Null) || path.isEmpty())
        fail("Invalid configuration path");
    if (path == "~" || path.startsWith("~/"))
        return QDir::cleanPath(QDir::homePath() + path.mid(1));
    return QDir::cleanPath(QDir(base).absoluteFilePath(path));
}

// A custom -c path is relative to the compositor's cwd, not the shell's.
QSet<QString> sessionPaths()
{
    QSet<QString> paths;
    const QDir proc("/proc");
    const auto entries = proc.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Unsorted);
    for (const auto &entry : entries) {
        if (!entry.fileName().toUInt() || entry.ownerId() != getuid())
            continue;
        QFile file(entry.filePath() + "/cmdline");
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const auto args = file.readAll().split('\0');
        if (QFileInfo(QString::fromUtf8(args.value(0))).fileName() != "niri" || args.contains("msg") ||
            args.contains("validate"))
            continue;
        for (qsizetype i = 1; i < args.size(); ++i) {
            QByteArray value;
            if (args[i] == "-c" || args[i] == "--config")
                value = args.value(++i);
            else if (args[i].startsWith("--config="))
                value = args[i].mid(9);
            if (value.isEmpty())
                continue;
            const auto cwd = QFileInfo(entry.filePath() + "/cwd").canonicalFilePath();
            if (cwd.isEmpty() && !value.startsWith('/'))
                fail("Cannot resolve relative niri configuration path");
            paths.insert(absolute(QFile::decodeName(value), cwd));
        }
    }
    return paths;
}

bool regularFile(const QString &path)
{
    struct stat info{};
    if (::stat(QFile::encodeName(path).constData(), &info) == 0) {
        if (!S_ISREG(info.st_mode))
            fail("Configuration is not a regular file: " + path);
        return true;
    }
    if (errno == ENOENT)
        return false;
    fail(path + ": " + QString::fromLocal8Bit(strerror(errno)));
}
} // namespace

QString mainPath(const Object &request)
{
    QString path = request.value("main").toString();
    if (path.isEmpty())
        path = qEnvironmentVariable("NIRI_CONFIG");
    if (!path.isEmpty())
        return absolute(path, QDir::currentPath());
    const auto candidates = sessionPaths();
    if (candidates.size() > 1)
        fail("Multiple niri configuration paths are in use");
    if (!candidates.isEmpty())
        return *candidates.cbegin();
    const auto home = qEnvironmentVariable("XDG_CONFIG_HOME");
    return absolute("niri/config.kdl", home.isEmpty() ? QDir::homePath() + "/.config" : home);
}

QString pathKey(const QString &path)
{
    // Resolve links in existing ancestors even when the fragment does not exist yet.
    std::error_code error;
    const auto real = std::filesystem::weakly_canonical(QFile::encodeName(path).constData(), error);
    if (error)
        fail(path + ": " + QString::fromStdString(error.message()));
    return QFile::decodeName(real.c_str());
}

QString readText(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        fail(path + ": " + file.errorString());
    const auto bytes = file.readAll();
    if (file.error() != QFileDevice::NoError)
        fail(path + ": " + file.errorString());
    if (!bytes.isValidUtf8())
        fail("Invalid UTF-8: " + path);
    // QString::fromUtf8 consumes a leading BOM. It is part of the unedited source.
    if (bytes.startsWith("\xef\xbb\xbf"))
        return QChar(0xfeff) + QString::fromUtf8(bytes.mid(3));
    return bytes.isEmpty() ? QStringLiteral("") : QString::fromUtf8(bytes);
}

QString readOptional(const QString &path) { return regularFile(path) ? readText(path) : QString(); }

Graph::Graph(const QString &root, const QSet<QString> &repair, const QMap<QString, QString> &replacements,
             bool tolerant)
    : main(root)
{
    QSet<QString> stack;
    const auto visit = [&](auto &&self, const QString &logical, bool optional) -> void {
        const auto path = pathKey(logical);
        if (targets.contains(logical) && targets.value(logical) != path)
            fail("Include link changed while reading; reload before saving");
        targets.insert(logical, path);
        if (stack.contains(path))
            fail("Recursive include: " + path);
        if (stack.size() > 64)
            fail("Include depth exceeds 64");
        const bool seen = files.contains(path);
        auto &stored = files[path];
        const auto text = replacements.contains(path) ? replacements.value(path) : readOptional(path);
        if (seen && (stored.isNull() != text.isNull() || stored != text))
            fail("Configuration changed while reading; reload before saving");
        if (text.isNull()) {
            missing.insert(path);
            if (optional || repair.contains(path))
                return;
            fail("Included configuration is missing: " + path);
        }
        if (!seen) {
            stored = text;
            documents.insert(path, parse(text));
        }
        stack.insert(path);
        const auto nodes = documents.value(path);
        for (const auto &node : nodes) {
            if (node.name != "include") {
                ordered.append({path, node});
                continue;
            }
            if (node.args.size() != 1 || !node.args.first().isString() || !node.children.isEmpty() ||
                node.props.size() > (node.props.contains("optional") ? 1 : 0))
                fail("Invalid include in " + path);
            const auto child = absolute(node.args.first().toString(), QFileInfo(logical).absolutePath());
            const auto key = qMakePair(path, node.start);
            self(self, child, node.props.value("optional").toBool());
            const auto target = targets.value(child);
            if (includes.contains(key) && includes.value(key) != target)
                fail("The same linked file has different relative include contexts; manage it manually");
            includes.insert(key, target);
            references.insert(target);
        }
        stack.remove(path);
    };
    try {
        visit(visit, main, false);
    } catch (const std::exception &exception) {
        if (!tolerant)
            throw;
        error = QString::fromUtf8(exception.what());
    }
}

QString Graph::revision() const
{
    QCryptographicHash hash(QCryptographicHash::Sha256);
    for (auto it = files.cbegin(); it != files.cend(); ++it) {
        Array pair{it.key(), it.value().isNull() ? QJsonValue(QJsonValue::Null) : QJsonValue(it.value())};
        hash.addData(QJsonDocument(pair).toJson(QJsonDocument::Compact));
    }
    return QString::fromLatin1(hash.result().toHex());
}

void Graph::unchanged() const
{
    for (auto it = targets.cbegin(); it != targets.cend(); ++it) {
        if (pathKey(it.key()) != it.value())
            fail("Include link changed externally; reload before saving");
    }
    for (auto it = files.cbegin(); it != files.cend(); ++it) {
        const auto current = readOptional(it.key());
        if (current.isNull() != it.value().isNull() || current != it.value())
            fail("Configuration changed externally; reload before saving");
    }
}

QString invokeNiri(const QString &program, const QStringList &arguments, int timeout)
{
    QProcess process;
    process.start(program, arguments, QIODevice::ReadOnly);
    if (!process.waitForStarted(timeout))
        fail(program + ": " + process.errorString());
    if (!process.waitForFinished(timeout)) {
        process.kill();
        process.waitForFinished();
        fail(program + ": timed out");
    }
    const auto out = QString::fromUtf8(process.readAllStandardOutput()).trimmed();
    const auto err = QString::fromUtf8(process.readAllStandardError()).trimmed();
    if (process.exitStatus() != QProcess::NormalExit)
        fail(err.isEmpty() ? program + ": crashed" : err);
    if (process.exitCode() != 0)
        throw Rejected((!err.isEmpty()   ? err
                        : !out.isEmpty() ? out
                                         : QStringLiteral("niri validation failed"))
                           .toStdString());
    return out;
}

void Graph::validate(const QString &program) const
{
    // Keep include boundaries and ordering, including absolute references to staged files.
    QTemporaryDir directory(QDir::tempPath() + "/clavis-niri-validate-XXXXXX");
    if (!directory.isValid())
        fail(directory.errorString());
    QMap<QString, QString> staged;
    for (auto it = files.cbegin(); it != files.cend(); ++it)
        staged.insert(it.key(), directory.filePath(QString::number(staged.size()) + ".kdl"));
    for (auto it = files.cbegin(); it != files.cend(); ++it) {
        if (it.value().isNull())
            continue;
        QList<Change> changes;
        const auto nodes = documents.value(it.key());
        for (auto node : nodes) {
            if (node.name == "include") {
                node.args = {staged.value(includes.value({it.key(), node.start}))};
                changes.append({node.start, node.end, render(node)});
            }
        }
        replaceFile(staged.value(it.key()), splice(it.value(), changes));
    }
    invokeNiri(program, {"validate", "-c", staged.value(targets.value(main))}, 20000);
}
} // namespace Clavis::NiriConfig

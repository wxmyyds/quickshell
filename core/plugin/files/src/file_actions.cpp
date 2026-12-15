#include <gio/gdesktopappinfo.h>
#include <gio/gio.h>
#include "desktop_files.h"
#include "file_metadata.h"
#include <QDeadlineTimer>
#include <QFileInfo>
#include <QTimer>
#include <QtConcurrentRun>

namespace {
constexpr int RevealTimeoutMs = 3000;
constexpr int OpenTimeoutMs = 5000;

GAppInfo *defaultApp(GFile *file)
{
    auto *info = g_file_query_info(file, G_FILE_ATTRIBUTE_STANDARD_CONTENT_TYPE, G_FILE_QUERY_INFO_NONE,
                                   nullptr, nullptr);
    if (!info)
        return nullptr;
    // A file:// scheme handler is a file manager, not necessarily the default
    // application for this file's content. Resolve the MIME association first.
    const auto *type = g_file_info_get_content_type(info);
    auto *app = type ? g_app_info_get_default_for_type(type, false) : nullptr;
    g_object_unref(info);
    return app;
}

bool showItem(const QString &path)
{
    auto *bus = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, nullptr);
    if (!bus)
        return false;
    const auto uri = QUrl::fromLocalFile(path).toEncoded();
    const char *uris[] = {uri.constData(), nullptr};
    constexpr auto manager = "org.freedesktop.FileManager1";
    auto *reply = g_dbus_connection_call_sync(bus, manager, "/org/freedesktop/FileManager1", manager,
                                              "ShowItems", g_variant_new("(^ass)", uris, ""),
                                              G_VARIANT_TYPE_UNIT, G_DBUS_CALL_FLAGS_NONE, RevealTimeoutMs,
                                              nullptr, nullptr);
    g_object_unref(bus);
    if (!reply)
        return false;
    g_variant_unref(reply);
    return true;
}

bool blocked(const QFileInfo &file)
{
    static const QStringList extensions{"desktop", "appimage", "exe", "com", "bat", "cmd"};
    return file.isExecutable() || extensions.contains(file.suffix().toLower()) ||
           extensions.contains(QFileInfo(file.canonicalFilePath()).suffix().toLower());
}

QVariantMap failure(const QString &code, const QString &message)
{
    return {{"ok", false}, {"error", QVariantMap{{"code", code}, {"message", message}}}};
}

QVariantMap timeoutError()
{
    return failure("file_action_timeout", "The system did not confirm the request in time");
}

QVariantMap perform(const QString &action, const QString &path, QDeadlineTimer deadline)
{
    if (!path.startsWith('/') || path.contains(QChar::Null) || !path.isValidUtf16())
        return failure("invalid_path", "An absolute UTF-8 local path is required");
    const QFileInfo file(path);
    const bool exists = file.exists();
    const auto success = [exists](const QString &mode) -> QVariantMap {
        return {{"ok", true}, {"error", QVariant::fromValue(nullptr)}, {"mode", mode}, {"fileExists", exists}};
    };
    QString target = path;
    if (action == "open") {
        if (!exists)
            return failure("file_missing", "The file or link target no longer exists");
        if (!file.isDir() && !file.isFile())
            return failure("file_unsupported", "This filesystem entry cannot be opened");
        if (!file.isDir() && blocked(file))
            return failure("file_execution_blocked",
                           "Use Apps to launch this item, or show it in the file manager");
    } else if (action == "reveal") {
        target = file.path();
        if (!QFileInfo(target).isDir())
            return failure("directory_missing", "The containing folder no longer exists");
        // A dangling symlink can still be selected. A removed item cannot.
        if ((exists || file.isSymLink()) && !deadline.hasExpired() && showItem(path))
            return success("reveal");
    } else {
        return failure("file_action_failed", "Unable to open or show this item");
    }

    if (deadline.hasExpired())
        return timeoutError();
    auto *local = g_file_new_for_path(target.toUtf8().constData());
    auto *app = defaultApp(local);
    if (!app) {
        g_object_unref(local);
        return failure("file_action_failed", "Unable to open or show this item");
    }
    GList files{local, nullptr, nullptr};
    const bool launched = !deadline.hasExpired() && g_app_info_launch(app, &files, nullptr, nullptr);
    g_object_unref(app);
    g_object_unref(local);
    if (deadline.hasExpired())
        return timeoutError();
    if (!launched)
        return failure("file_action_failed", "Unable to open or show this item");
    return success(action == "open" ? "open" : "directory");
}
} // namespace

QString DesktopFiles::defaultApplicationForFile(const QUrl &url) const
{
    const auto local = FileMetadata::localUrl(url);
    if (local.isEmpty())
        return {};
    auto *file = g_file_new_for_path(local.toLocalFile().toUtf8().constData());
    auto *app = defaultApp(file);
    g_object_unref(file);
    if (!app)
        return {};
    QString path;
    if (G_IS_DESKTOP_APP_INFO(app))
        path = QString::fromUtf8(g_desktop_app_info_get_filename(G_DESKTOP_APP_INFO(app)));
    g_object_unref(app);
    return path;
}

uint DesktopFiles::requestFileAction(const QString &action, const QString &path)
{
    const uint id = ++m_actionId;
    auto *watcher = new QFutureWatcher<QVariantMap>(this);
    auto *timer = new QTimer(watcher);
    timer->setSingleShot(true);
    timer->setTimerType(Qt::PreciseTimer);
    const auto complete = [this, action, path, id](QVariantMap result) {
        result.insert("schemaVersion", 1);
        result.insert("command", "file." + action);
        result.insert("path", path);
        emit fileActionFinished(id, result);
    };
    connect(timer, &QTimer::timeout, this, [complete] { complete(timeoutError()); });
    connect(watcher, &QFutureWatcherBase::finished, this, [watcher, timer, complete] {
        watcher->deleteLater();
        if (timer->isActive()) {
            timer->stop();
            complete(watcher->result());
        }
    });
    const int budget = OpenTimeoutMs + (action == "reveal" ? RevealTimeoutMs : 0);
    timer->start(budget);
    const QDeadlineTimer deadline(budget, Qt::PreciseTimer);
    watcher->setFuture(QtConcurrent::run(perform, action, path, deadline));
    return id;
}

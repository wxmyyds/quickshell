#include "installed_packages.h"

#include <alpm.h>
#include <glib.h>
#include <QFile>
#include <QFutureWatcher>
#include <QtConcurrentRun>
#include <cstdlib>
#include <memory>

namespace {
struct Snapshot {
    QVariantList packages;
    QHash<QString, QVariantMap> details;
    QString error;
};

struct DesktopEntry {
    QString name;
    QString icon;
};

DesktopEntry desktopEntry(const QDir &root, const alpm_filelist_t *files)
{
    constexpr QByteArrayView directory("usr/share/applications/");
    DesktopEntry result;
    for (size_t i = 0; files && i < files->count; ++i) {
        const QByteArrayView path(files->files[i].name);
        if (!path.startsWith(directory) || !path.endsWith(".desktop") ||
            path.sliced(directory.size()).contains('/'))
            continue;
        const auto file = QFile::encodeName(root.filePath(QString::fromUtf8(path)));
        g_autoptr(GKeyFile) entry = g_key_file_new();
        g_autoptr(GError) error = nullptr;
        if (!g_key_file_load_from_file(entry, file.constData(), G_KEY_FILE_NONE, &error)) {
            qWarning("%s: %s", file.constData(), error->message);
            continue;
        }
        g_autofree char *type =
            g_key_file_get_string(entry, G_KEY_FILE_DESKTOP_GROUP, G_KEY_FILE_DESKTOP_KEY_TYPE, nullptr);
        if (g_strcmp0(type, G_KEY_FILE_DESKTOP_TYPE_APPLICATION) != 0 ||
            g_key_file_get_boolean(entry, G_KEY_FILE_DESKTOP_GROUP, G_KEY_FILE_DESKTOP_KEY_HIDDEN, nullptr) ||
            g_key_file_get_boolean(entry, G_KEY_FILE_DESKTOP_GROUP, G_KEY_FILE_DESKTOP_KEY_NO_DISPLAY,
                                   nullptr))
            continue;
        const auto localized = [entry](const char *key) {
            g_autofree char *value =
                g_key_file_get_locale_string(entry, G_KEY_FILE_DESKTOP_GROUP, key, nullptr, nullptr);
            return QString::fromUtf8(value).trimmed();
        };
        DesktopEntry candidate{localized(G_KEY_FILE_DESKTOP_KEY_NAME),
                               localized(G_KEY_FILE_DESKTOP_KEY_ICON)};
        if (!candidate.name.isEmpty())
            return candidate;
        if (result.icon.isEmpty())
            result = candidate;
    }
    return result;
}

QByteArray declaration(const alpm_list_t *node)
{
    std::unique_ptr<char, decltype(&std::free)> text(
        alpm_dep_compute_string(static_cast<alpm_depend_t *>(node->data)), &std::free);
    return QByteArray(text.get());
}

class Providers {
  public:
    void add(alpm_pkg_t *package)
    {
        // Prefer a matching literal name over a virtual provider, regardless of cache order.
        candidates[alpm_pkg_get_name(package)].prepend(package);
        for (auto *node = alpm_pkg_get_provides(package); node; node = node->next)
            candidates[static_cast<alpm_depend_t *>(node->data)->name].append(package);
    }

    QStringList resolve(const alpm_depend_t *dependency, const QByteArray &requirement)
    {
        const auto known = resolved.constFind(requirement);
        if (known != resolved.cend())
            return *known;
        QStringList matches;
        // Let libalpm apply Arch version and versioned-provides rules to just this name's candidates.
        const auto options = candidates.value(dependency->name);
        for (auto *package : options) {
            alpm_list_t single{package, &single, nullptr};
            if (alpm_find_satisfier(&single, requirement.constData()))
                matches.append(QString::fromUtf8(alpm_pkg_get_name(package)));
        }
        resolved.insert(requirement, matches);
        return matches;
    }

  private:
    QHash<QByteArray, QList<alpm_pkg_t *>> candidates;
    QHash<QByteArray, QStringList> resolved;
};

void collectPackages(Snapshot &snapshot, const QDir &root, const alpm_list_t *packages)
{
    Providers providers;
    for (auto *node = packages; node; node = node->next)
        providers.add(static_cast<alpm_pkg_t *>(node->data));

    QHash<QString, QStringList> requiredBy;
    for (auto *node = packages; node; node = node->next) {
        auto *package = static_cast<alpm_pkg_t *>(node->data);
        const QString name = QString::fromUtf8(alpm_pkg_get_name(package));
        const auto desktop = desktopEntry(root, alpm_pkg_get_files(package));
        QVariantMap row{{"packageName", name},
                        {"name", desktop.name},
                        {"icon", desktop.icon},
                        {"version", QString::fromUtf8(alpm_pkg_get_version(package))},
                        {"installedAt", qlonglong(alpm_pkg_get_installdate(package))},
                        {"isDependency", alpm_pkg_get_reason(package) == ALPM_PKG_REASON_DEPEND}};
        snapshot.packages.append(row);

        QVariantList dependencies;
        for (auto *dep = alpm_pkg_get_depends(package); dep; dep = dep->next) {
            const auto requirement = declaration(dep);
            const auto targets = providers.resolve(static_cast<alpm_depend_t *>(dep->data), requirement);
            // The tree follows one edge per requirement. Like pacman, index every satisfier in reverse.
            dependencies.append(QVariantMap{{"requirement", QString::fromUtf8(requirement)},
                                            {"packageName", targets.value(0)}});
            for (const auto &target : targets) {
                auto &consumers = requiredBy[target];
                // All requirements of one consumer are visited together, including aliases.
                if (consumers.isEmpty() || consumers.constLast() != name)
                    consumers.append(name);
            }
        }
        QStringList conflicts;
        for (auto *conflict = alpm_pkg_get_conflicts(package); conflict; conflict = conflict->next)
            conflicts.append(QString::fromUtf8(declaration(conflict)));
        row.insert("description", QString::fromUtf8(alpm_pkg_get_desc(package)));
        row.insert("dependencies", dependencies);
        row.insert("conflicts", conflicts);
        snapshot.details.insert(name, row);
    }
    for (auto it = snapshot.details.begin(); it != snapshot.details.end(); ++it)
        it->insert("requiredBy", requiredBy.value(it.key()));
}

Snapshot readPackages(const QDir &root)
{
    const QDir database(root.filePath("var/lib/pacman"));
    // libalpm can initialize a missing local database. Only open an existing one.
    QFile version(database.filePath("local/ALPM_DB_VERSION"));
    if (!version.open(QIODevice::ReadOnly))
        return {{}, {}, version.fileName() + ": " + version.errorString()};

    QString diagnostic; // The log callback context must outlive the handle.
    alpm_errno_t error = ALPM_ERR_OK;
    std::unique_ptr<alpm_handle_t, decltype(&alpm_release)> handle(
        alpm_initialize(QFile::encodeName(root.absolutePath()).constData(),
                        QFile::encodeName(database.absolutePath()).constData(), &error),
        &alpm_release);
    if (!handle)
        return {{}, {}, QString::fromUtf8(alpm_strerror(error))};
    // Local database read errors may be reported through the log even with a non-null cache.
    const auto logError = [](void *context, alpm_loglevel_t level, const char *format, va_list args) {
        auto &message = *static_cast<QString *>(context);
        if (level == ALPM_LOG_ERROR && message.isEmpty()) {
            g_autofree char *text = g_strdup_vprintf(format, args);
            message = QString::fromUtf8(text).trimmed();
        }
    };
    if (alpm_option_set_logcb(handle.get(), logError, &diagnostic) != 0)
        return {{}, {}, QString::fromUtf8(alpm_strerror(alpm_errno(handle.get())))};
    auto *local = alpm_get_localdb(handle.get());
    if (!local || alpm_db_get_valid(local) != 0)
        return {{}, {}, QString::fromUtf8(alpm_strerror(alpm_errno(handle.get())))};
    const auto *packages = alpm_db_get_pkgcache(local);
    if (!packages && alpm_errno(handle.get()) != ALPM_ERR_OK)
        return {{}, {}, QString::fromUtf8(alpm_strerror(alpm_errno(handle.get())))};
    Snapshot snapshot;
    collectPackages(snapshot, root, packages);
    if (!diagnostic.isEmpty())
        return {{}, {}, diagnostic};
    return snapshot;
}
} // namespace

InstalledPackages::InstalledPackages(QObject *parent) : InstalledPackages(QDir::root(), parent) {}

InstalledPackages::InstalledPackages(const QDir &root, QObject *parent) : QObject(parent), m_root(root) {}

QVariantMap InstalledPackages::details(const QString &packageName) const
{
    return m_details.value(packageName);
}

void InstalledPackages::refresh()
{
    if (m_loading)
        return;
    m_loading = true;
    emit loadingChanged();
    auto *watcher = new QFutureWatcher<Snapshot>(this);
    connect(watcher, &QFutureWatcherBase::finished, this, [this, watcher] {
        const auto snapshot = watcher->result();
        watcher->deleteLater();
        const bool changed = m_error != snapshot.error;
        m_error = snapshot.error;
        m_packages = snapshot.packages;
        m_details = snapshot.details;
        if (changed)
            emit errorChanged();
        emit packagesChanged();
        m_loading = false;
        emit loadingChanged();
    });
    watcher->setFuture(QtConcurrent::run(readPackages, m_root));
}

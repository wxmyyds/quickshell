#include "installed_packages.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

namespace {
// pacman local DB v9. No sync DB, host packages, desktop cache or running shell required.
class LocalRoot {
  public:
    QTemporaryDir root;

    bool write(const QString &path, const QByteArray &data)
    {
        if (!root.isValid())
            return false;
        QFile file(root.filePath(path));
        return QDir().mkpath(QFileInfo(file).absolutePath()) && file.open(QIODevice::WriteOnly) &&
               file.write(data) == data.size() && file.flush();
    }

    bool init() { return write("var/lib/pacman/local/ALPM_DB_VERSION", "9\n"); }

    bool install(const QByteArray &name, const QByteArray &version, const QByteArray &fields = {},
                 const QByteArray &files = {})
    {
        const QString path = "var/lib/pacman/local/" + QString::fromUtf8(name + '-' + version) + '/';
        return write(path + "desc", "%NAME%\n" + name + "\n\n%VERSION%\n" + version +
                                        "\n\n%DESC%\nPackage description\n\n%INSTALLDATE%\n2200000000\n\n" +
                                        fields) &&
               write(path + "files", "%FILES%\n" + files + "\n");
    }
};

QVariantMap rowFor(const InstalledPackages &source, const QString &name)
{
    const auto rows = source.packages();
    for (const auto &row : rows)
        if (row.toMap().value("packageName") == name)
            return row.toMap();
    return {};
}
} // namespace

class InstalledPackagesTest : public QObject {
    Q_OBJECT

  private slots:
    void initTestCase() { QVERIFY(qputenv("LANGUAGE", "fr_CA:fr")); }

    void readsLocalOnlyPackagesAndOwnedDesktopMetadata()
    {
        LocalRoot db;
        QVERIFY(db.init());
        QVERIFY(db.install("editor-git", "1:2.0.r2-1", {},
                           "usr/share/applications/org.example.Editor.desktop\n"));
        QVERIFY(db.install("library", "4-2", "%REASON%\n1\n\n", "usr/share/examples/library.desktop\n"));
        QVERIFY(db.install("nameless", "1-1", {}, "usr/share/applications/nameless.desktop\n"));
        QVERIFY(db.write(
            "usr/share/applications/org.example.Editor.desktop",
            "[Desktop "
            "Entry]\nType=Application\nName=Editor\nName[fr]=Éditeur\nIcon=edit\nIcon[fr]=edit-fr\n"));
        QVERIFY(db.write("usr/share/applications/nameless.desktop",
                         "[Desktop Entry]\nType=Application\nGenericName=Not a name\nIcon=custom\n"));
        const QByteArray unrelated = "[Desktop Entry]\nType=Application\nName=Unrelated\nIcon=wrong\n";
        QVERIFY(db.write("usr/share/examples/library.desktop", unrelated));
        QVERIFY(db.write("usr/share/applications/library.desktop", unrelated));

        InstalledPackages source(QDir(db.root.path()));
        QVERIFY(!source.loading());
        QVERIFY(source.packages().isEmpty());
        QSignalSpy published(&source, &InstalledPackages::packagesChanged);
        source.refresh();
        QVERIFY(source.loading());
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        QCOMPARE(published.count(), 1);
        QCOMPARE(source.packages().size(), 3);
        const QVariantMap summary{{"packageName", "editor-git"}, {"name", "Éditeur"},
                                  {"icon", "edit-fr"},           {"version", "1:2.0.r2-1"},
                                  {"installedAt", 2200000000LL}, {"isDependency", false}};
        const auto editor = rowFor(source, "editor-git");
        const auto details = source.details("editor-git");
        for (auto it = summary.cbegin(); it != summary.cend(); ++it) {
            QCOMPARE(editor.value(it.key()), it.value());
            QCOMPARE(details.value(it.key()), it.value());
        }
        QCOMPARE(details.value("description").toString(), QString("Package description"));
        const auto library = rowFor(source, "library");
        QCOMPARE(library.value("isDependency"), QVariant(true));
        QCOMPARE(library.value("name"), QVariant(QString()));
        QCOMPARE(library.value("icon"), QVariant(QString()));
        QCOMPARE(source.details("nameless").value("name"), QVariant(QString()));
        QCOMPARE(source.details("nameless").value("icon").toString(), QString("custom"));
        QVERIFY(source.details("unknown").isEmpty());
    }

    void choosesVisibleApplicationBeforeHiddenHelpers()
    {
        LocalRoot db;
        QVERIFY(db.init());
        QVERIFY(
            db.install("editor", "1-1", {},
                       "usr/share/applications/a-helper.desktop\nusr/share/applications/b-hidden.desktop\n"
                       "usr/share/applications/c-link.desktop\nusr/share/applications/editor.desktop\n"));
        QVERIFY(db.write("usr/share/applications/a-helper.desktop",
                         "[Desktop Entry]\nType=Application\nNoDisplay=true\nName=Helper\nIcon=helper\n"));
        QVERIFY(db.write("usr/share/applications/b-hidden.desktop",
                         "[Desktop Entry]\nType=Application\nHidden=true\nName=Hidden\nIcon=hidden\n"));
        QVERIFY(db.write("usr/share/applications/c-link.desktop",
                         "[Desktop Entry]\nType=Link\nName=Link\nURL=https://example.org\n"));
        QVERIFY(db.write("usr/share/applications/editor.desktop",
                         "[Desktop Entry]\nType=Application\nName=Editor\nIcon=edit\n"));
        QVERIFY(db.install("service", "1-1", {}, "usr/share/applications/service.desktop\n"));
        QVERIFY(db.write("usr/share/applications/service.desktop",
                         "[Desktop Entry]\nType=Application\nNoDisplay=true\nName=Service\nIcon=daemon\n"));

        InstalledPackages source(QDir(db.root.path()));
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        QCOMPARE(rowFor(source, "editor").value("name").toString(), QString("Editor"));
        QCOMPARE(source.details("editor").value("icon").toString(), QString("edit"));
        const auto service = rowFor(source, "service");
        QCOMPARE(service.value("packageName").toString(), QString("service"));
        QCOMPARE(service.value("name"), QVariant(QString()));
        QCOMPARE(service.value("icon"), QVariant(QString()));
    }

    void resolvesVersionsAndIndexesEveryMatchingProvider()
    {
        LocalRoot db;
        QVERIFY(db.init());
        QVERIFY(db.install("app", "1-1",
                           "%DEPENDS%\ncodec>=2.10\ncodec>2.10\ncodec<2.10\napi>=3\nabi=7-64\n"
                           "unversioned>=1\nmissing\n\n%CONFLICTS%\nold<2\nother\n\n"));
        QVERIFY(db.install("codec", "2.10-1"));
        QVERIFY(db.install("a-alternate", "99-1", "%PROVIDES%\ncodec=2.10\napi=2\nunversioned\n\n"));
        QVERIFY(db.install("api", "2-1"));
        QVERIFY(db.install("provider", "1-1", "%PROVIDES%\napi=3\nabi=7-64\n\n"));

        InstalledPackages source(QDir(db.root.path()));
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        const auto app = source.details("app");
        const auto dependencies = app.value("dependencies").toList();
        QCOMPARE(dependencies.size(), 7);
        QMap<QString, QString> resolved;
        for (const auto &entry : dependencies) {
            const auto dep = entry.toMap();
            QVERIFY(dep.contains("packageName"));
            resolved.insert(dep.value("requirement").toString(), dep.value("packageName").toString());
        }
        const QMap<QString, QString> expected{
            {"codec>=2.10", "codec"}, {"codec>2.10", ""},     {"codec<2.10", ""}, {"api>=3", "provider"},
            {"abi=7-64", "provider"}, {"unversioned>=1", ""}, {"missing", ""}};
        QCOMPARE(resolved, expected);
        QCOMPARE(app.value("conflicts").toStringList(), QStringList({"old<2", "other"}));
        QCOMPARE(source.details("codec").value("requiredBy").toStringList(), QStringList{"app"});
        QCOMPARE(source.details("provider").value("requiredBy").toStringList(), QStringList{"app"});
        QCOMPARE(source.details("api").value("requiredBy"), QVariant(QStringList{}));
        QCOMPARE(source.details("a-alternate").value("requiredBy").toStringList(), QStringList{"app"});
    }

    void listsConsumersForBothMatchingVirtualProviders()
    {
        LocalRoot db;
        QVERIFY(db.init());
        QVERIFY(db.install("consumer", "1-1", "%DEPENDS%\nvirtual\n\n"));
        QVERIFY(db.install("first", "1-1", "%PROVIDES%\nvirtual\n\n"));
        QVERIFY(db.install("second", "1-1", "%PROVIDES%\nvirtual\n\n"));
        InstalledPackages source(QDir(db.root.path()));
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        const auto edges = source.details("consumer").value("dependencies").toList();
        QCOMPARE(edges.size(), 1);
        const auto target = edges.constFirst().toMap().value("packageName").toString();
        QVERIFY(target == "first" || target == "second");
        const auto other = target == "first" ? "second" : "first";
        QCOMPARE(source.details(target).value("requiredBy").toStringList(), QStringList{"consumer"});
        QCOMPARE(source.details(other).value("requiredBy").toStringList(), QStringList{"consumer"});
    }

    void refusesToInitializeOrRepairTheDatabaseAndCanRefreshAgain()
    {
        LocalRoot db;
        QVERIFY(db.root.isValid());
        const QDir root(db.root.path());
        QVERIFY(root.mkpath("var/lib/pacman"));
        InstalledPackages source(root);
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY(source.error().contains("ALPM_DB_VERSION"));
        QVERIFY(!root.exists("var/lib/pacman/local"));
        QVERIFY(db.write("var/lib/pacman/local/ALPM_DB_VERSION", "999\n"));
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY(!source.error().isEmpty());
        QFile marker(root.filePath("var/lib/pacman/local/ALPM_DB_VERSION"));
        QVERIFY(marker.open(QIODevice::ReadOnly));
        QCOMPARE(marker.readAll(), QByteArray("999\n"));
        marker.close();
        QVERIFY(db.init());
        QVERIFY(db.install("old", "1-1"));
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        QCOMPARE(source.packages().size(), 1);
        QCOMPARE(source.details("old").value("packageName").toString(), QString("old"));
        QVERIFY(QDir(root.filePath("var/lib/pacman/local/old-1-1")).removeRecursively());
        source.refresh();
        QTRY_VERIFY(!source.loading());
        QVERIFY2(source.error().isEmpty(), qPrintable(source.error()));
        QVERIFY(source.packages().isEmpty());
        QVERIFY(source.details("old").isEmpty());
        QVERIFY(!root.exists("var/lib/pacman/db.lck"));
    }
};

QTEST_GUILESS_MAIN(InstalledPackagesTest)
#include "installed_packages_test.moc"

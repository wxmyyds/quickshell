#include "desktop_files.h"
#include "file_metadata.h"
#include "folder_sort_model.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QQmlComponent>
#include <QProcess>
#include <QProcessEnvironment>
#include <QSignalSpy>
#include <QStandardItemModel>
#include <QTemporaryDir>
#include <QTest>

class DesktopFilesTest : public QObject {
    Q_OBJECT
  private slots:
    void localFilesUseMimeHandlersInsteadOfSchemeHandler()
    {
        const auto fixture = qEnvironmentVariable("CLAVIS_FILE_ASSOCIATION_FIXTURE");
        if (!fixture.isEmpty()) {
            DesktopFiles files;
            const auto editor = fixture + "/share/applications/editor.desktop";
            const auto manager = fixture + "/share/applications/manager.desktop";
            for (const auto &name : {"notes # 中文.md", "example.cpp", "plain.txt"})
                QCOMPARE(files.defaultApplicationForFile(QUrl::fromLocalFile(fixture + '/' + name)), editor);
            QCOMPARE(files.defaultApplicationForFile(QUrl::fromLocalFile(fixture)), manager);
            QVERIFY(files.defaultApplicationForFile(QUrl::fromLocalFile(fixture + "/missing")).isEmpty());
            QVERIFY(files.defaultApplicationForFile(QUrl("https://example.com/test.md")).isEmpty());
            return;
        }
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        QVERIFY(QDir().mkpath(dir.filePath("share/applications")));
        QVERIFY(QDir().mkpath(dir.filePath("config")));
        const auto write = [&](const QString &name, const QByteArray &content) {
            QFile file(dir.filePath(name));
            return file.open(QIODevice::WriteOnly) && file.write(content) == content.size();
        };
        QVERIFY(write("share/applications/editor.desktop",
                      "[Desktop Entry]\nType=Application\nName=Editor\nExec=/usr/bin/true %F\n"
                      "Terminal=true\nMimeType=text/plain;text/markdown;text/x-c++src;\n"));
        QVERIFY(write("share/applications/manager.desktop",
                      "[Desktop Entry]\nType=Application\nName=Manager\nExec=/usr/bin/true %f\n"
                      "Terminal=true\nMimeType=inode/directory;x-scheme-handler/file;\n"));
        QVERIFY(write("config/mimeapps.list",
                      "[Default Applications]\ntext/plain=editor.desktop;\ntext/markdown=editor.desktop;\n"
                      "text/x-c++src=editor.desktop;\ninode/directory=manager.desktop;\n"
                      "x-scheme-handler/file=manager.desktop;\n"));
        QVERIFY(write("notes # 中文.md", "# A markdown document\n"));
        QVERIFY(write("example.cpp", "int main() { return 0; }\n"));
        QVERIFY(write("plain.txt", "A plain text document\n"));
        // GIO caches XDG paths and MIME defaults; resolve in a fresh process and
        // never change the user's associations or actually launch an application.
        auto environment = QProcessEnvironment::systemEnvironment();
        environment.insert("CLAVIS_FILE_ASSOCIATION_FIXTURE", dir.path());
        environment.insert("XDG_CONFIG_HOME", dir.filePath("config"));
        environment.insert("XDG_CONFIG_DIRS", dir.filePath("config"));
        environment.insert("XDG_DATA_HOME", dir.filePath("share"));
        environment.insert("GIO_USE_VFS", "local");
        QProcess process;
        process.setProcessEnvironment(environment);
        process.start(QCoreApplication::applicationFilePath(),
                      {"localFilesUseMimeHandlersInsteadOfSchemeHandler"});
        QVERIFY(process.waitForFinished());
        const auto output = process.readAllStandardOutput() + process.readAllStandardError();
        QVERIFY2(process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0, output.constData());
    }
    void boundedFileSearch()
    {
        if (!qEnvironmentVariableIsSet("CLAVIS_FD_FIXTURE")) {
            QTemporaryDir dir;
            QVERIFY(dir.isValid());
            QFile fd(dir.filePath("fdfind"));
            QVERIFY(fd.open(QIODevice::WriteOnly));
            fd.write(R"sh(#!/bin/sh
while [ "$#" -gt 0 ] && [ "$1" != -- ]; do shift; done
[ "$#" = 3 ] && [ "$3" = "$HOME" ] || exit 1
case "$2" in
    -foo) printf '%s\0' "$HOME/x-foo" "$HOME/-foo 2.txt" "$HOME/-FOO/" "$HOME/x-foo" "$HOME/-foo link" ;;
    cap) i=0; while [ "$i" -lt 400 ]; do printf '%s\0' "$HOME/cap$i"; i=$((i + 1)); done ;;
    many) printf '%s\0' "$HOME"/many* ;;
    bad) printf '%s' "$HOME/incomplete" ;;
    *) exit 2 ;;
esac
)sh");
            fd.close();
            QVERIFY(fd.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
            QVERIFY(QDir().mkdir(dir.filePath("-FOO")));
            QVERIFY(QFile::link(dir.filePath("missing"), dir.filePath("-foo link")));
            for (const auto &name : {"x-foo", "-foo 2.txt", "cap0"})
                QVERIFY(QFile(dir.filePath(name)).open(QIODevice::WriteOnly));
            for (int i = 0; i < 51; ++i)
                QVERIFY(QFile(dir.filePath("many" + QString::number(i))).open(QIODevice::WriteOnly));
            auto environment = QProcessEnvironment::systemEnvironment();
            environment.insert("CLAVIS_FD_FIXTURE", "1");
            environment.insert("HOME", dir.path());
            environment.insert("PATH", dir.path());
            QProcess process;
            process.setProcessEnvironment(environment);
            process.start(QCoreApplication::applicationFilePath(), {"boundedFileSearch"});
            QVERIFY(process.waitForFinished());
            const auto output = process.readAllStandardOutput() + process.readAllStandardError();
            QVERIFY2(process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0,
                     output.constData());
            return;
        }
        DesktopFiles files;
        QVERIFY(files.fileStatus().value("canSearch").toBool());
        QSignalSpy results(&files, &DesktopFiles::fileSearchFinished);
        files.searchFiles("bad", 1);
        files.cancelFileSearch();
        files.searchFiles("-foo", 2);
        QVERIFY(results.wait(5000));
        QCOMPARE(results.first().first().toInt(), 2);
        const auto result = results.takeFirst().at(1).toMap();
        QVERIFY(!result.value("limited").toBool());
        const auto entries = result.value("entries").toList();
        QCOMPARE(entries.size(), 4);
        QCOMPARE(entries.at(0).toMap().value("name").toString(), "-FOO");
        QVERIFY(entries.at(0).toMap().value("isDirectory").toBool());
        QCOMPARE(entries.at(1).toMap().value("name").toString(), "-foo 2.txt");
        QCOMPARE(entries.at(2).toMap().value("kind").toString(), "symlink");
        QVERIFY(!entries.at(2).toMap().value("targetAvailable").toBool());
        QCOMPARE(entries.at(3).toMap().value("name").toString(), "x-foo");
        files.searchFiles("many", 3);
        QVERIFY(results.wait(5000));
        const auto many = results.takeFirst().at(1).toMap();
        QVERIFY(many.value("limited").toBool());
        QCOMPARE(many.value("entries").toList().size(), 50);
        files.searchFiles("cap", 4);
        QVERIFY(results.wait(5000));
        const auto cap = results.takeFirst().at(1).toMap();
        QVERIFY(cap.value("limited").toBool());
        QCOMPARE(cap.value("entries").toList().size(), 1);
        files.searchFiles("bad", 5);
        QVERIFY(results.wait(5000));
        QCOMPARE(results.takeFirst().at(1).toMap().value("error").toString(), "file_search_failed");
    }
    void fileActionErrors()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const auto desktop = dir.filePath("entry.Desktop");
        QVERIFY(QFile(desktop).open(QIODevice::WriteOnly));
        const auto link = dir.filePath("notes.txt");
        QVERIFY(QFile::link(desktop, link));
        DesktopFiles files;
        QSignalSpy results(&files, &DesktopFiles::fileActionFinished);
        const auto check = [&](const QString &action, const QString &path, const QString &code) {
            const auto id = files.requestFileAction(action, path);
            QVERIFY(results.wait(5000));
            const auto signal = results.takeFirst();
            QCOMPARE(signal.first().toUInt(), id);
            const auto response = signal.at(1).toMap();
            QCOMPARE(response.value("command").toString(), "file." + action);
            QCOMPARE(response.value("path").toString(), path);
            QVERIFY(!response.value("ok").toBool());
            QCOMPARE(response.value("error").toMap().value("code").toString(), code);
        };
        check("open", "relative.txt", "invalid_path");
        check("open", link, "file_execution_blocked");
        QVERIFY(QFile::remove(desktop));
        check("open", link, "file_missing");
        check("reveal", dir.filePath("missing/item"), "directory_missing");
    }
    void referencesPreserveNamesAndSymlinks()
    {
        QTemporaryDir dir;
        const QString name = dir.filePath(QStringLiteral("中文 # 100%.txt"));
        QFile file(name);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("target");
        file.close();
        const auto url = QUrl::fromLocalFile(name);
        const auto info = FileMetadata::read(url);
        QCOMPARE(QUrl(info.value("url").toString()).toLocalFile(), name);
        QVERIFY(info.value("available").toBool());
        const auto link = dir.filePath("link.txt");
        QVERIFY(QFile::link(name, link));
        QCOMPARE(FileMetadata::localUrl(QUrl::fromLocalFile(link)).toLocalFile(), link);
        QVERIFY(FileMetadata::read(QUrl::fromLocalFile(link)).value("isLink").toBool());
        QVERIFY(FileMetadata::localUrl(QUrl("https://example.com/file")).isEmpty());
        QVERIFY(FileMetadata::localUrl(QUrl("file://server/share/file")).isEmpty());
        QVERIFY(FileMetadata::localUrl(QUrl("file:///tmp/file?query")).isEmpty());
        QVERIFY(FileMetadata::localUrl(QUrl("file:///tmp/a%00b")).isEmpty());
        const auto missing = FileMetadata::read(QUrl::fromLocalFile(dir.filePath("unmounted")));
        QVERIFY(!missing.value("available").toBool());
        QVERIFY(!missing.value("url").toString().isEmpty());
    }
    void nativeSortAndUpdates()
    {
        QTemporaryDir dir;
        QStandardItemModel source;
        source.setItemRoleNames({{Qt::UserRole, "fileUrl"}});
        for (const auto &name : {"file10.txt", "file2.txt", "image.png"}) {
            QFile file(dir.filePath(name));
            QVERIFY(file.open(QIODevice::WriteOnly));
            file.write(name);
            file.close();
            auto *item = new QStandardItem;
            item->setData(QUrl::fromLocalFile(file.fileName()), Qt::UserRole);
            source.appendRow(item);
        }
        FolderSortModel model;
        model.setSourceModel(&source);
        QCOMPARE(model.rowCount(), 3);
        QCOMPARE(model.get(0).value("name").toString(), "file2.txt");
        QCOMPARE(model.get(1).value("name").toString(), "file10.txt");
        model.setOrder("size");
        QCOMPARE(model.get(0).value("name").toString(), "file10.txt");
        model.setOrder("kind");
        const auto firstType = model.get(0).value("mimeType").toString();
        QVERIFY(!firstType.isEmpty());
        source.removeRow(0);
        QCOMPARE(model.rowCount(), 2);
        model.setOrder("created");
        QCOMPARE(model.get(-1), QVariantMap{});
        QCOMPARE(model.get(2), QVariantMap{});
    }
    void trashFailureNeverDeletesOtherFiles()
    {
        QTemporaryDir dir;
        QFile target(dir.filePath("keep.txt"));
        QVERIFY(target.open(QIODevice::WriteOnly));
        target.write("keep");
        target.close();
        DesktopFiles files;
        QSignalSpy results(&files, &DesktopFiles::finished);
        QVERIFY(!files.moveToTrash({QUrl("https://example.com/file")}));
        QVERIFY(files.moveToTrash({QUrl::fromLocalFile(dir.filePath("missing"))}));
        QVERIFY(results.wait(5000));
        QCOMPARE(results.at(0).at(1).toInt(), 0);
        QVERIFY(!results.at(0).at(2).toStringList().isEmpty());
        QVERIFY(QFileInfo::exists(target.fileName()));
        QVERIFY(!files.canOpenWith("org.clavis.Settings"));
        QVERIFY(!files.openWith("org.clavis.Settings", {QUrl::fromLocalFile(target.fileName())}));
    }
    void liveDirectoryRefreshKeepsOneRowPerFile()
    {
        QTemporaryDir dir;
        QFile first(dir.filePath("first.txt"));
        QVERIFY(first.open(QIODevice::WriteOnly));
        first.close();
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData("import Qt.labs.folderlistmodel\nFolderListModel { "
                          "showDotAndDotDot: false; sortField: FolderListModel.Unsorted }",
                          QUrl());
        QScopedPointer<QObject> object(component.create());
        QVERIFY2(object, qPrintable(component.errorString()));
        auto *source = qobject_cast<QAbstractItemModel *>(object.data());
        QVERIFY(source);
        object->setProperty("folder", QUrl::fromLocalFile(dir.path()));
        FolderSortModel model;
        model.setSourceModel(source);
        // Views read rows from change notifications while FolderListModel refreshes.
        connect(&model, &FolderSortModel::countChanged, &model, [&model] {
            for (int row = 0; row < model.rowCount(); ++row)
                model.get(row);
        });
        QTRY_COMPARE(source->rowCount(), 1);
        QTRY_COMPARE(model.rowCount(), 1);
        QFile second(dir.filePath("second.txt"));
        QVERIFY(second.open(QIODevice::WriteOnly));
        second.close();
        QTRY_COMPARE(source->rowCount(), 2);
        QTRY_COMPARE(model.rowCount(), 2);
        QCOMPARE(model.get(0).value("name").toString(), "first.txt");
        QCOMPARE(model.get(1).value("name").toString(), "second.txt");
        QVERIFY(first.remove());
        QTRY_COMPARE(source->rowCount(), 1);
        QTRY_COMPARE(model.rowCount(), 1);
        QCOMPARE(model.get(0).value("name").toString(), "second.txt");
    }
};
QTEST_GUILESS_MAIN(DesktopFilesTest)
#include "desktop_files_test.moc"

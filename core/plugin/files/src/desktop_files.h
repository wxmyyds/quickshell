#pragma once
#include <QFileSystemWatcher>
#include <QFutureWatcher>
#include <QObject>
#include <QQmlEngine>
#include <QUrl>
#include <QVariantMap>
class DesktopFiles : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(int trashCount READ trashCount NOTIFY trashChanged)
    Q_PROPERTY(bool trashAvailable READ trashAvailable NOTIFY trashChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
  public:
    explicit DesktopFiles(QObject *parent = nullptr);
    ~DesktopFiles() override;
    int trashCount() const { return m_trashCount; }
    bool trashAvailable() const { return m_trashAvailable; }
    bool busy() const { return m_busy; }
    Q_INVOKABLE QVariantMap info(const QUrl &url) const;
    Q_INVOKABLE QUrl thumbnail(const QUrl &url) const;
    Q_INVOKABLE void watchUrls(const QStringList &urls);
    Q_INVOKABLE bool moveToTrash(const QList<QUrl> &urls);
    Q_INVOKABLE bool emptyTrash();
    Q_INVOKABLE QString defaultApplicationForFile(const QUrl &url) const;
    Q_INVOKABLE bool canOpenWith(const QString &desktopId) const;
    Q_INVOKABLE bool openWith(const QString &desktopId, const QList<QUrl> &urls);
    Q_INVOKABLE void refreshTrash();
    Q_INVOKABLE QVariantMap fileStatus() const;
    Q_INVOKABLE void searchFiles(const QString &query, int generation);
    void searchRoots(const QString &query, int generation, const QStringList &roots, int limit);
    Q_INVOKABLE void cancelFileSearch();
    Q_INVOKABLE uint requestFileAction(const QString &action, const QString &path);
  signals:
    void trashChanged();
    void busyChanged();
    void filesChanged();
    void fileSearchFinished(int generation, const QVariantMap &result);
    void fileActionFinished(uint requestId, const QVariantMap &response);
    void finished(const QString &action, int succeeded, const QStringList &errors);

  private:
    void watchFiles();
    bool startProcess(const QString &action, const QString &program, const QStringList &arguments);
    QFutureWatcher<QVariantMap> *m_search = nullptr;
    uint m_actionId = 0;
    QFileSystemWatcher m_watcher;
    QStringList m_urls;
    void *m_monitor = nullptr;
    int m_trashCount = 0;
    bool m_trashAvailable = false;
    bool m_refreshing = false;
    bool m_refreshAgain = false;
    bool m_busy = false;
};

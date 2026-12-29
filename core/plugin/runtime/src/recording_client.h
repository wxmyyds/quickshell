#pragma once

#include "runtime/recording_state.h"
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Client only: the external recorder owns the session and all output files.
class RecordingClient : public QObject {
    Q_OBJECT
    QML_ANONYMOUS
    Q_PROPERTY(QVariantMap session READ session NOTIFY sessionChanged)
    Q_PROPERTY(QString pending READ pending NOTIFY pendingChanged)
  public:
    explicit RecordingClient(const QString &kind, QObject *parent);
    ~RecordingClient() override;
    QVariantMap session() const { return m_state.current().toVariantMap(); }
    QString pending() const { return m_pending; }
    Q_INVOKABLE bool start(const QStringList &arguments);
    Q_INVOKABLE bool stop();
  signals:
    void sessionChanged();
    void pendingChanged();
    void completed(const QString &command, bool ok, int exitCode);
    void failed(const QVariantMap &error);
    void saved(const QString &path);

  private:
    void request(QProcess &process, const QString &action, const QStringList &arguments = {});
    void submit(const QString &action, const QStringList &arguments = {});
    void attach(QProcess *process, const QString &action);
    void handle(const QString &action, const QByteArray &line, int exitCode);
    void subscribe();
    void readEvents();
    void disconnected();
    const QString m_kind;
    const QString m_program;
    QString m_pending;
    Clavis::Runtime::RecordingState m_state;
    QProcess m_watch;
    QTimer m_retry;
    bool m_awaitingSnapshot = false;
    QVariantMap m_watchError;
    int m_attempts = 0;
};

class RecordingClients : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(RecordingClient *screen READ screen CONSTANT)
    Q_PROPERTY(RecordingClient *audio READ audio CONSTANT)
  public:
    explicit RecordingClients(QObject *parent = nullptr) : QObject(parent) {}
    RecordingClient *screen() { return &m_screen; }
    RecordingClient *audio() { return &m_audio; }

  private:
    RecordingClient m_screen{"record", this};
    RecordingClient m_audio{"audio", this};
};

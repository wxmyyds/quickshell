#include "recording_client.h"
#include "runtime/clavis_paths.h"
#include <QCoreApplication>

RecordingClient::RecordingClient(const QString &kind, QObject *parent)
    : QObject(parent), m_kind(kind), m_program(Clavis::Runtime::ClavisPaths::fromEnvironment().stableKey())
{
    m_retry.setSingleShot(true);
    connect(&m_retry, &QTimer::timeout, this, &RecordingClient::subscribe);
    m_watch.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    connect(&m_watch, &QProcess::readyReadStandardOutput, this, &RecordingClient::readEvents);
    connect(&m_watch, &QProcess::finished, this, &RecordingClient::disconnected);
    connect(&m_watch, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            disconnected();
    });
    QTimer::singleShot(0, this, [this] { submit("status"); });
}

RecordingClient::~RecordingClient()
{
    // Never dispatch an event into a partially destroyed session.
    m_watch.disconnect(this);
    if (m_watch.state() != QProcess::NotRunning)
        m_watch.kill();
}

bool RecordingClient::start(const QStringList &arguments)
{
    if (!m_pending.isEmpty() || m_state.active())
        return false;
    submit("start", arguments);
    return true;
}

bool RecordingClient::stop()
{
    const auto state = m_state.current().value("state").toString();
    if (!m_pending.isEmpty() || (state != "recording" && state != "paused"))
        return false;
    submit("stop");
    return true;
}

void RecordingClient::submit(const QString &action, const QStringList &arguments)
{
    if (action != "status") {
        m_pending = action;
        emit pendingChanged();
    }
    // A QML engine reload must not kill a pending stop/finalization command.
    // Its cleanup is owned by the application, not the subscribing QML engine.
    auto *process = new QProcess(QCoreApplication::instance());
    process->setProcessChannelMode(QProcess::ForwardedErrorChannel);
    connect(process, &QProcess::finished, process, &QObject::deleteLater);
    connect(process, &QProcess::errorOccurred, process, [process](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this, [this, action](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            handle(action, {}, -1);
    });
    connect(process, &QProcess::finished, this,
            [this, process, action](int code, QProcess::ExitStatus status) {
                handle(action, process->readAllStandardOutput(), status == QProcess::NormalExit ? code : -1);
            });
    process->start(m_program, QStringList{m_kind, action} + arguments + QStringList{"--json"},
                   QIODevice::ReadOnly);
}

void RecordingClient::handle(const QString &action, const QByteArray &line, int exitCode)
{
    const auto command = m_kind + '.' + action;
    const auto update = m_state.consume(command, line, exitCode);
    const auto errorCode = update.error.value("code").toString();
    const bool stale = errorCode == "stale_recording_state";
    const bool busy = action == "status" && errorCode == "recording_busy";
    const bool watching = action == "watch";
    if (watching && !update.ok && !update.sessionError && !stale) {
        m_watchError = update.error.toVariantMap();
        if (m_watch.state() == QProcess::Running)
            m_watch.kill();
        return;
    }
    if (busy)
        m_awaitingSnapshot = true;
    else if (!stale && (update.ok || update.sessionError)) {
        m_awaitingSnapshot = false;
        m_watchError.clear();
        if (!m_state.active())
            m_retry.stop();
    }
    if (update.changed)
        emit sessionChanged();
    if (action == m_pending) {
        m_pending.clear();
        emit pendingChanged();
    }
    if (action != "watch")
        emit completed(command, update.ok, exitCode);
    if (update.cancelled)
        emit cancelled();
    else if (!update.ok && !stale && !busy && !update.error.isEmpty())
        emit failed(update.error.toVariantMap());
    if (update.saved)
        emit saved(m_state.current().value("outputPath").toString());
    if (action == "watch")
        return;
    if (busy || m_state.active()) {
        m_attempts = 0;
        m_retry.stop();
        subscribe();
    }
}

void RecordingClient::subscribe()
{
    if (m_watch.state() == QProcess::NotRunning)
        m_watch.start(m_program, {m_kind, "watch", "--format", "jsonl"}, QIODevice::ReadOnly);
}

void RecordingClient::readEvents()
{
    while (m_watch.canReadLine())
        handle("watch", m_watch.readLine(), 0);
}

void RecordingClient::disconnected()
{
    readEvents();
    const auto tail = m_watch.readAllStandardOutput().trimmed();
    if (!tail.isEmpty())
        handle("watch", tail, 0);
    if (!m_state.active() && !m_awaitingSnapshot)
        return;
    if (++m_attempts <= 3)
        m_retry.start(1000 * m_attempts);
    else if (!m_watchError.isEmpty())
        emit failed(m_watchError);
    else
        emit failed({{"code", "recording_watch_unavailable"}});
}

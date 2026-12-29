#include "recording_client.h"
#include <QCoreApplication>
#include <QJsonArray>
#include <QJsonDocument>

RecordingClient::RecordingClient(const QString &kind, QObject *parent)
    : QObject(parent), m_kind(kind), m_program(QStringLiteral("clavis-recording"))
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
    // A previous QML engine may have submitted a command which is still
    // running. Reattach to its acknowledgement: snapshots alone are silent.
    const auto pending = QCoreApplication::instance()->findChildren<QProcess *>("clavis-recording." + m_kind,
                                                                                Qt::FindDirectChildrenOnly);
    for (auto *process : pending) {
        if (process->state() == QProcess::NotRunning)
            continue;
        m_pending = process->property("recordingAction").toString();
        attach(process, m_pending);
        break;
    }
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

void RecordingClient::request(QProcess &process, const QString &action, const QStringList &arguments)
{
    if (m_kind == "audio") {
        QStringList args{m_kind, action};
        args.append(arguments);
        if (action != "watch")
            args.append("--json");
        process.start(m_program, args, QIODevice::ReadOnly);
        return;
    }
    const QJsonObject message{{"schemaVersion", 1},
                              {"action", action},
                              {"arguments", QJsonArray::fromStringList(arguments)}};
    process.start(m_program);
    process.write(QJsonDocument(message).toJson(QJsonDocument::Compact));
    process.closeWriteChannel();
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
    if (action != "status") {
        process->setObjectName("clavis-recording." + m_kind);
        process->setProperty("recordingAction", action);
    }
    attach(process, action);
    request(*process, action, arguments);
}

void RecordingClient::attach(QProcess *process, const QString &action)
{
    // A replacement engine can be created before the old one is destroyed.
    // Only the most recent subscriber may consume the reply.
    const auto subscription = process->property("recordingSubscription").toUInt() + 1;
    process->setProperty("recordingSubscription", subscription);
    connect(process, &QProcess::errorOccurred, this,
            [this, process, subscription, action](QProcess::ProcessError error) {
                if (error == QProcess::FailedToStart &&
                    process->property("recordingSubscription").toUInt() == subscription)
                    handle(action, {}, -1);
            });
    connect(process, &QProcess::finished, this,
            [this, process, subscription, action](int code, QProcess::ExitStatus status) {
                if (process->property("recordingSubscription").toUInt() != subscription)
                    return;
                handle(action, process->readAllStandardOutput(), status == QProcess::NormalExit ? code : -1);
            });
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
    if (!update.ok && !stale && !busy && !update.error.isEmpty())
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
        request(m_watch, "watch");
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

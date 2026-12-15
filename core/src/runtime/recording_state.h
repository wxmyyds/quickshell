#pragma once

#include <QByteArray>
#include <QJsonObject>

namespace Clavis::Runtime {

// A command can fail without returning a session (for example a busy status query).
struct RecordingUpdate {
    bool ok = false;
    bool changed = false;
    bool snapshot = false;
    bool saved = false;
    bool cancelled = false;
    bool sessionError = false;
    QJsonObject error;
};

class RecordingState {
  public:
    RecordingUpdate consume(const QString &command, const QByteArray &line, int exitCode = 0);
    QJsonObject current() const { return m_current; }
    bool active() const;

  private:
    QJsonObject m_current;
    qint64 m_savedAt = -1;
    qint64 m_reportedErrorAt = -1;
};

} // namespace Clavis::Runtime

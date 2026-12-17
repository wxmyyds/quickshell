#include "shell_logging.h"
#include <QMutex>

namespace {
// Quickshell may create the next engine before retiring the previous one.
QMutex mutex;
int mutedEngines = 0;
QtMessageHandler previous = nullptr;
void discard(QtMsgType, const QMessageLogContext &, const QString &) {}
} // namespace

ShellLogging::~ShellLogging() { setMuted(false); }

void ShellLogging::setMuted(bool muted)
{
    if (m_muted == muted)
        return;
    {
        QMutexLocker lock(&mutex);
        m_muted = muted;
        if (muted) {
            if (++mutedEngines == 1)
                previous = qInstallMessageHandler(discard);
        } else if (--mutedEngines == 0) {
            const auto current = qInstallMessageHandler(previous);
            if (current != discard)
                qInstallMessageHandler(current);
            previous = nullptr;
        }
    }
    emit mutedChanged();
}

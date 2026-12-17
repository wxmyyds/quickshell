#include "shell_logging.h"
#include <QTest>
#include <QScopeGuard>

namespace {
QStringList messages;
void capture(QtMsgType, const QMessageLogContext &, const QString &message) { messages.append(message); }
} // namespace

class ShellLoggingTest : public QObject {
    Q_OBJECT
  private slots:
    void toggleAcrossOverlappingEngines()
    {
        const auto previous = qInstallMessageHandler(capture);
        auto restore = qScopeGuard([previous] { qInstallMessageHandler(previous); });
        ShellLogging replacement;
        qInfo("before");
        {
            ShellLogging original;
            original.setMuted(true);
            original.setMuted(true);
            qDebug("debug");
            qInfo("info");
            qWarning("warning");
            qCritical("critical");
            replacement.setMuted(true);
        }
        qWarning("during reload");
        replacement.setMuted(false);
        replacement.setMuted(false);
        qInfo("after");
        QCOMPARE(messages, QStringList({"before", "after"}));
    }
};
QTEST_GUILESS_MAIN(ShellLoggingTest)
#include "shell_logging_test.moc"

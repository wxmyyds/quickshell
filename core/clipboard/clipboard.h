#pragma once

#include <QByteArray>
#include <QJsonObject>
#include <QStringList>

namespace Clipboard {
constexpr qsizetype MaxPayload = 64 * 1024 * 1024;
constexpr int MaxItems = 750;
constexpr int DetailLimit = 262144;

enum ExitCode { Success = 0, Failure = 1, Usage = 2, Dependency = 3 };
struct Result {
    ExitCode status;
    QJsonObject fields;
    QString message;
};
Result fail(ExitCode status, const QString &code, const QString &message, QJsonObject fields = {});
Result config(const QString &requested = {});

struct Tools {
    QString history, copy, paste;
    Tools();
    QJsonObject dependencies() const;
    QJsonObject common() const;
};
struct Output {
    bool ok = false;
    bool oversized = false;
    QByteArray bytes;
};
Output run(const QString &program, const QStringList &args, const QByteArray &input = {});
bool publish(const QString &program, const QString &mime, const QByteArray &bytes);
bool watcherRunning();
Result watch(const Tools &tools);
Result store(const Tools &tools, bool fromStdin);

QJsonObject summary(const QString &id, const QString &preview);
Result inspect(const QString &id, const QByteArray &bytes, bool restoring, QJsonObject fields);
bool removePreviews(const QString &id);
} // namespace Clipboard

#include "clipboard.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <cerrno>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <sys/stat.h>
#include <unistd.h>

namespace Clipboard {
namespace {
bool valid(int limit) { return limit >= 50 && limit <= MaxItems && limit % 50 == 0; }

// QJsonDocument accepts 500.0 as 500. Locate the original top-level integer
// token after JSON validation; updating just that token also preserves unknown
// settings (including numeric precision) from other versions.
qsizetype limitOffset(const QByteArray &json)
{
    int depth = 0;
    qsizetype offset = -1;
    for (qsizetype i = 0; i < json.size(); ++i) {
        char c = json[i];
        if (c == '{' || c == '[')
            ++depth;
        if (c == '}' || c == ']')
            --depth;
        if (c != '"')
            continue;
        auto start = i;
        while (++i < json.size() && json[i] != '"') {
            if (json[i] == '\\')
                ++i;
        }
        if (depth != 1)
            continue;
        auto next = i + 1;
        while (next < json.size() && json[next] <= ' ')
            ++next;
        if (next >= json.size() || json[next] != ':')
            continue;
        auto key =
            QJsonDocument::fromJson("[" + json.mid(start, i - start + 1) + "]").array().first().toString();
        if (key != "maxItems")
            continue;
        while (++next < json.size() && json[next] <= ' ') {
        }
        offset = next;
    }
    return offset;
}
} // namespace

Result config(const QString &requested)
{
    const bool update = !requested.isNull();
    const int limit = requested.toInt();
    if (update && (!valid(limit) || !QRegularExpression(R"(\A[0-9]+\z)").match(requested).hasMatch()))
        return fail(Usage, "invalid_clipboard_limit",
                    "max-items must be an integer from 50 to 750 in steps of 50");
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/key";
    const QString path = dir + "/clipboard.json";
    const auto readError = [] {
        return fail(Failure, "clipboard_config_read_failed", "unable to read valid clipboard configuration");
    };
    const auto writeError = [] {
        return fail(Failure, "clipboard_config_write_failed", "unable to save clipboard configuration");
    };
    QByteArray json = "{\"maxItems\":500}\n";
    struct stat info{};
    if (::lstat(QFile::encodeName(path).constData(), &info) == 0) {
        QFile file(path);
        if (!QFileInfo(path).isFile() || !file.open(QIODevice::ReadOnly))
            return readError();
        json = file.readAll();
        if (file.error() != QFile::NoError || !json.isValidUtf8())
            return readError();
    } else if (errno != ENOENT)
        return readError();
    const int current = QJsonDocument::fromJson(json).object().value("maxItems").toInt();
    if (!valid(current))
        return readError();
    const auto offset = limitOffset(json);
    const QByteArray token = QByteArray::number(current);
    if (offset < 0 || offset + token.size() >= json.size() || json.mid(offset, token.size()) != token ||
        !QByteArray(",} \r\n\t").contains(json.at(offset + token.size())))
        return readError();
    if (update) {
        json.replace(offset, token.size(), QByteArray::number(limit));
        QSaveFile file(path);
        if (!QDir().mkpath(dir) || !file.open(QIODevice::WriteOnly) ||
            !file.setPermissions(QFile::ReadOwner | QFile::WriteOwner) || file.write(json) != json.size() ||
            !file.flush() || ::fsync(file.handle()) != 0 || !file.commit())
            return writeError();
    }
    const int value = update ? limit : current;
    return {Success, {{"maxItems", value}}, QString::number(value)};
}
} // namespace Clipboard

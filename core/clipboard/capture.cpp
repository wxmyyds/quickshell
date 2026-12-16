#include "clipboard.h"

#include <algorithm>
#include <cerrno>
#include <QRegularExpression>
#include <tuple>
#include <unistd.h>

namespace Clipboard {
namespace {
QString preferred(const QStringList &offers)
{
    static const QStringList priority = {"x-special/gnome-copied-files",
                                         "text/uri-list",
                                         "image/png",
                                         "image/jpeg",
                                         "image/webp",
                                         "image/gif",
                                         "text/plain",
                                         "text/markdown",
                                         "text/html",
                                         "text/*",
                                         "application/json",
                                         "application/xml",
                                         "application/xhtml+xml"};
    // Compare normalized types but pass wl-paste the exact offered spelling.
    std::tuple<qsizetype, int, QString> best{priority.size(), 0, QString()};
    for (auto offer : offers) {
        offer = offer.trimmed();
        auto parts = offer.toLower().split(';');
        const auto base = parts.takeFirst().trimmed();
        auto rank = priority.indexOf(base);
        if (rank < 0 && base.startsWith("text/") && base.size() > 5)
            rank = priority.indexOf("text/*");
        if (rank < 0 || offer.contains(QChar::Null))
            continue;
        int encoding = parts.isEmpty() ? 1 : 2;
        for (auto part : parts) {
            if (part.trimmed().remove(' ').remove('"') == "charset=utf-8")
                encoding = 0;
        }
        best = std::min(best, std::make_tuple(rank, encoding, offer));
    }
    return std::get<2>(best);
}
} // namespace

Result store(const Tools &tools, bool fromStdin)
{
    const QJsonObject deps{{"dependencies", tools.dependencies()}};
    if (tools.history.isEmpty() || tools.paste.isEmpty())
        return fail(Dependency, "clipboard_dependency_unavailable", "cliphist and wl-paste are required",
                    deps);
    auto fields = tools.common();
    fields["available"] = true;
    fields["stored"] = false;
    const auto sensitive = [&]() {
        fields["skippedSensitive"] = true;
        return Result{Success, fields, "Sensitive clipboard entry skipped"};
    };
    const auto tooLarge = [&]() {
        return fail(Failure, "clipboard_payload_too_large", "clipboard payload exceeds the safe limit", deps);
    };
    const auto readFailed = [&]() {
        return fail(Failure, "clipboard_read_failed", "unable to read clipboard selection", deps);
    };
    const auto state = qEnvironmentVariable("CLIPBOARD_STATE").toLower();
    const auto type = fromStdin ? qEnvironmentVariable("CLIPBOARD_TYPE").trimmed() : QString();
    if (state == "sensitive" || type.compare("x-kde-passwordManagerHint", Qt::CaseInsensitive) == 0)
        return sensitive();
    QByteArray data;
    if (fromStdin && state != "nil" && state != "clear") {
        char buffer[65536];
        for (;;) {
            auto size = ::read(STDIN_FILENO, buffer, sizeof(buffer));
            if (size == 0)
                break;
            if (size < 0 && errno == EINTR)
                continue;
            if (size < 0)
                return readFailed();
            if (size > MaxPayload - data.size())
                return tooLarge();
            data.append(buffer, size);
        }
    }
    if (state == "nil" || state == "clear" || (fromStdin && data.isEmpty())) {
        fields["selectedMime"] = type;
        return {Success, fields, "Empty clipboard event skipped"};
    }
    const auto types = run(tools.paste, {"--list-types"});
    if (types.oversized)
        return tooLarge();
    const auto offers =
        QString::fromUtf8(types.bytes).split(QRegularExpression("[\r\n]"), Qt::SkipEmptyParts);
    for (const auto &offer : offers) {
        if (offer.section(';', 0, 0).trimmed().compare("x-kde-passwordManagerHint", Qt::CaseInsensitive) == 0)
            return sensitive();
    }
    const auto captured = preferred({type});
    // The callback and a second Wayland offer query are not atomic. Keep
    // supported callback bytes if the source changed or the read failed.
    auto selected = types.ok ? preferred(offers) : QString();
    if (!captured.isEmpty() && (!types.ok || !offers.contains(captured))) {
        selected = captured;
        fields["captureFallback"] = types.ok ? "offer_changed" : "offer_query_failed";
    }
    if (selected.isEmpty())
        return fail(Failure, "clipboard_mime_unsupported", "clipboard selection has no supported MIME", deps);
    if (selected != captured) {
        const auto selection = run(tools.paste, {"--no-newline", "--type", selected});
        if (selection.oversized)
            return tooLarge();
        if (selection.ok)
            data = selection.bytes;
        else if (!captured.isEmpty()) {
            selected = captured;
            fields["captureFallback"] = "offer_read_failed";
        } else
            return readFailed();
    }
    fields["selectedMime"] = selected;
    if (data.isEmpty())
        return {Success, fields, "Empty clipboard event skipped"};
    const auto limit = config();
    if (limit.status != Success)
        return limit;
    const auto saved =
        run(tools.history, {"-max-items", QString::number(limit.fields.value("maxItems").toInt()), "store"},
            data);
    if (!saved.ok)
        return fail(Failure, "cliphist_store_failed", "unable to store clipboard entry", fields);
    fields["stored"] = true;
    return {Success, fields, "Clipboard entry stored"};
}
} // namespace Clipboard

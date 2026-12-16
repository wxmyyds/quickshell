#include "config.h"

#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <cstdio>

namespace Clavis::NiriConfig {
namespace {
int number(const QString &value)
{
    bool ok = false;
    const auto result = value.toInt(&ok);
    if (!ok)
        fail("Invalid integer: " + value);
    return result;
}

// Keep the positional contracts used by the three existing shell entry points.
Object wrapper(const QStringList &args)
{
    const auto kind = args.first();
    const auto mode = args.value(1);
    Object request;
    QString fragment;
    if (kind == "--cursor" && args.size() >= 7 && args.size() <= 9) {
        if (args[5] != "true" && args[5] != "false")
            fail("Invalid hide-when-typing value");
        fragment = args[1];
        request = {{"operation", args.value(8) == "configure" ? "setup" : "update"},
                   {"feature", "cursor"},
                   {"main", args[2]},
                   {"theme", args[3]},
                   {"size", number(args[4])},
                   {"hideTyping", args[5] == "true"},
                   {"hideAfter", number(args[6])},
                   {"niri", args.value(7, "niri")}};
    } else if (kind == "--effects" && args.size() >= 5 && args.size() <= 6) {
        if (args[4] != "true" && args[4] != "false")
            fail("Invalid X-Ray value");
        if (mode != "write" && mode != "configure")
            fail("Invalid effects operation");
        fragment = args[3];
        request = {{"operation", mode == "configure" ? "setup" : "update"},
                   {"feature", "effects"},
                   {"main", args[2]},
                   {"xray", args[4] == "true"},
                   {"niri", args.value(5, "niri")}};
    } else if (kind == "--fragment" && mode == "configure" && args.size() >= 4 && args.size() <= 5) {
        fragment = args[3];
        request = {{"operation", "setup"},
                   {"main", args[2]},
                   {"feature", QFileInfo(fragment).completeBaseName()},
                   {"niri", args.value(4, "niri")}};
    } else {
        fail("Invalid configuration arguments");
    }
    if (request.value("main").toString().isEmpty() ||
        QFileInfo(fragment).absoluteFilePath() !=
            fragmentPath(mainPath(request), request.value("feature").toString()))
        fail("Only the corresponding clavis fragment can be written");
    return request;
}

Object dispatch(QStringList args)
{
    if (args.value(0).startsWith("--"))
        return run(wrapper(args));
    const bool display = args.value(0) == "preview";
    if (display)
        args.removeFirst();
    if (args.size() > 1)
        fail("Expected a single JSON request");
    QByteArray data;
    if (args.isEmpty()) {
        QFile input;
        if (!input.open(stdin, QIODevice::ReadOnly))
            fail(input.errorString());
        data = input.readAll();
    } else {
        data = args.first().toUtf8();
    }
    QJsonParseError error;
    const auto doc = QJsonDocument::fromJson(data, &error);
    if (!doc.isObject())
        fail(doc.isNull() ? error.errorString() : QStringLiteral("Expected a JSON object"));
    return display ? preview(doc.object()) : run(doc.object());
}
} // namespace
} // namespace Clavis::NiriConfig

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    int code = 0;
    QJsonObject response;
    try {
        response = Clavis::NiriConfig::dispatch(app.arguments().mid(1));
    } catch (const std::exception &error) {
        response = {{"schemaVersion", 1}, {"error", QString::fromUtf8(error.what())}};
        std::fprintf(stderr, "%s\n", error.what());
        code = 1;
    }
    const auto bytes = QJsonDocument(response).toJson(QJsonDocument::Compact);
    if (std::puts(bytes.constData()) == EOF || std::fflush(stdout) != 0)
        return 1;
    return code;
}

#include <cmath>
#include <cstdio>

#include <QByteArray>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QString>
#include <QStringList>

#include "mcutool.h"

namespace {

struct Options {
    QString imagePath;
    QString seedColor;
    QString scheme = QStringLiteral("scheme-tonal-spot");
    QString mode; // empty = both, otherwise "dark" or "light"
    int spec = 2025;
    double contrast = 0.0;
    QString outputPrefix; // writes <prefix>-light.json / <prefix>-dark.json
    QString renderInput;
    QString renderOutput; // {mode} placeholder is replaced per mode
    QString event;
};

void usage()
{
    std::fprintf(stderr, "usage: clavis-mcu --image PATH | --color HEX\n"
                         "       [--scheme NAME] [--mode dark|light] [--spec 2021|2025] [--contrast N]\n"
                         "       --output-prefix DIR/colors  (writes -light.json/-dark.json)\n"
                         "       [--render-input PATH --render-output PATH]\n"
                         "       [--event core-ready|core-error]\n");
}

QByteArray eventJson(const QString &event, const QString &error)
{
    QJsonObject object;
    object["schemaVersion"] = 1;
    object["event"] = event;
    object["id"] = QString();
    object["error"] = error;
    return QJsonDocument(object).toJson(QJsonDocument::Compact) + '\n';
}

bool parseArgs(const QStringList &args, Options *opt)
{
    for (int i = 0; i < args.size(); ++i) {
        const QString &a = args[i];
        auto next = [&](QString *dest) {
            if (i + 1 >= args.size())
                return false;
            *dest = args[++i];
            return true;
        };
        if (a == "--image") {
            if (!next(&opt->imagePath))
                return false;
        } else if (a == "--color") {
            if (!next(&opt->seedColor))
                return false;
        } else if (a == "--scheme") {
            if (!next(&opt->scheme))
                return false;
        } else if (a == "--mode") {
            if (!next(&opt->mode))
                return false;
            if (opt->mode != "dark" && opt->mode != "light")
                return false;
        } else if (a == "--spec") {
            QString v;
            if (!next(&v))
                return false;
            opt->spec = v.toInt();
            if (opt->spec != 2021 && opt->spec != 2025)
                return false;
        } else if (a == "--contrast") {
            QString v;
            if (!next(&v))
                return false;
            bool ok = false;
            opt->contrast = v.toDouble(&ok);
            if (!ok || !std::isfinite(opt->contrast) || std::abs(opt->contrast) > 1.0)
                return false;
        } else if (a == "--output-prefix") {
            if (!next(&opt->outputPrefix))
                return false;
        } else if (a == "--render-input") {
            if (!next(&opt->renderInput))
                return false;
        } else if (a == "--render-output") {
            if (!next(&opt->renderOutput))
                return false;
        } else if (a == "--event") {
            if (!next(&opt->event))
                return false;
        } else {
            std::fprintf(stderr, "unknown argument: %s\n", a.toLocal8Bit().constData());
            return false;
        }
    }
    return true;
}

bool writeFile(const QString &path, const QByteArray &bytes, QString *error)
{
    const QFileInfo info(path);
    if (!info.dir().exists() && !QDir().mkpath(info.absolutePath())) {
        *error = QStringLiteral("cannot create directory for %1").arg(path);
        return false;
    }
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.commit()) {
        *error = QStringLiteral("cannot write %1: %2").arg(path, file.errorString());
        return false;
    }
    return true;
}

QByteArray rolesToJson(const clavis::mcu::RoleMap &roles, const QString &source)
{
    QJsonObject json;
    for (const auto &[key, value] : roles) {
        json[QString::fromStdString(key)] = QString::fromStdString(value);
    }
    json["source_color"] = source;
    QByteArray bytes = QJsonDocument(json).toJson(QJsonDocument::Indented);
    bytes += '\n';
    return bytes;
}

} // namespace

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QStringList args = app.arguments();
    args.removeFirst();

    if (args.contains("--help") || args.contains("-h")) {
        usage();
        return 0;
    }

    Options opt;
    if (args.isEmpty() || !parseArgs(args, &opt)) {
        usage();
        return 2;
    }
    if (opt.imagePath.isEmpty() == opt.seedColor.isEmpty()) {
        usage();
        return 2;
    }

    uint32_t seed = 0;
    QString error;
    if (!opt.seedColor.isEmpty()) {
        if (!clavis::mcu::seedFromColorString(opt.seedColor, &seed)) {
            error = QStringLiteral("invalid seed color: %1").arg(opt.seedColor);
        }
    } else {
        clavis::mcu::seedFromImage(opt.imagePath, &seed, &error);
    }
    if (!error.isEmpty()) {
        // The orchestrating shell emits core-error; stay silent so a failed run
        // never looks like a successful core-ready to the QML consumer.
        std::fprintf(stderr, "%s\n", error.toUtf8().constData());
        return 1;
    }
    const QString source = QStringLiteral("#%1").arg(seed & 0xffffff, 6, 16, QLatin1Char('0'));

    QString renderTemplateText;
    if (!opt.renderInput.isEmpty()) {
        QFile in(opt.renderInput);
        if (!in.open(QIODevice::ReadOnly)) {
            std::fprintf(stderr, "cannot read template %s\n", opt.renderInput.toUtf8().constData());
            return 1;
        }
        renderTemplateText = QString::fromUtf8(in.readAll());
        if (in.error() != QFileDevice::NoError) {
            std::fprintf(stderr, "%s\n", in.errorString().toUtf8().constData());
            return 1;
        }
    }

    for (const bool dark : {true, false}) {
        const QString mode = dark ? QStringLiteral("dark") : QStringLiteral("light");
        if (!opt.mode.isEmpty() && opt.mode != mode)
            continue;
        const clavis::mcu::RoleMap roles =
            clavis::mcu::generateRoles(seed, opt.scheme, dark, opt.spec, opt.contrast);

        if (!opt.outputPrefix.isEmpty()) {
            const QString path = opt.outputPrefix + QStringLiteral("-") + mode + QStringLiteral(".json");
            if (!writeFile(path, rolesToJson(roles, source), &error)) {
                std::fprintf(stderr, "%s\n", error.toUtf8().constData());
                return 1;
            }
        }
        if (!opt.renderInput.isEmpty()) {
            QString rendered;
            if (!clavis::mcu::renderTemplate(renderTemplateText, roles, &rendered, &error)) {
                std::fprintf(stderr, "%s\n", error.toUtf8().constData());
                return 1;
            }
            const QString outPath = opt.renderOutput.isEmpty()
                                        ? QString()
                                        : QString(opt.renderOutput).replace(QStringLiteral("{mode}"), mode);
            if (outPath.isEmpty()) {
                const QByteArray out = rendered.toUtf8();
                std::fwrite(out.constData(), 1, static_cast<size_t>(out.size()), stdout);
            } else if (!writeFile(outPath, rendered.toUtf8(), &error)) {
                std::fprintf(stderr, "%s\n", error.toUtf8().constData());
                return 1;
            }
        }
    }

    if (!opt.event.isEmpty()) {
        const QByteArray line = eventJson(opt.event, QString());
        std::fwrite(line.constData(), 1, static_cast<size_t>(line.size()), stdout);
    }
    return 0;
}

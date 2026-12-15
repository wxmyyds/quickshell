#include "weather_cache.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

QString WeatherCache::defaultPath()
{
    const QByteArray configured = qgetenv("XDG_CACHE_HOME");
    const QString base = configured.isEmpty() ? QDir::homePath() + "/.cache" : QString::fromUtf8(configured);
    const QString cacheDir = base + "/clavis";
    QDir().mkpath(cacheDir);
    return cacheDir + "/weather.json";
}

WeatherSnapshot WeatherCache::load(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    const auto document = QJsonDocument::fromJson(file.readAll());
    if (!document.isObject())
        return {};
    auto snapshot = WeatherSnapshot::fromVariantMap(document.object().toVariantMap());
    if (snapshot.valid)
        snapshot.status = "cache";
    return snapshot;
}

bool WeatherCache::save(const QString &path, const WeatherSnapshot &snapshot)
{
    QSaveFile file(path);
    if (!QDir().mkpath(QFileInfo(path).absolutePath()) || !file.open(QIODevice::WriteOnly))
        return false;
    const auto bytes = QJsonDocument::fromVariant(snapshot.toVariantMap()).toJson(QJsonDocument::Compact);
    return file.write(bytes) == bytes.size() && file.commit();
}

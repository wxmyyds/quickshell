#include "media_palette_plugin.h"

#include "media_palette_backend.h"

#include <QFutureWatcher>
#include <QTimer>
#include <QtConcurrentRun>

MediaPalettePlugin::MediaPalettePlugin(QObject *parent) : QObject(parent)
{
    const MediaPalette palette = MediaPaletteBackend::fallbackPalette(QColor(QStringLiteral("#88d0ec")));
    applyPalette(palette.primary, palette.onPrimary, palette.track);
}

QColor MediaPalettePlugin::primary() const { return m_primary; }

QColor MediaPalettePlugin::onPrimary() const { return m_onPrimary; }

QColor MediaPalettePlugin::track() const { return m_track; }

void MediaPalettePlugin::extract(const QString &artUrl, const QColor &fallback)
{
    // Players may replace a file in place or publish its URL before it is readable.
    // Coalesce queued requests, but never treat a URL as a permanent cache key.
    m_artUrl = artUrl.trimmed();
    m_fallback = fallback.isValid() ? fallback : QColor(QStringLiteral("#88d0ec"));
    if (m_pending)
        return;
    m_pending = true;
    if (!m_running)
        QTimer::singleShot(0, this, &MediaPalettePlugin::startExtraction);
}

void MediaPalettePlugin::startExtraction()
{
    m_running = true;
    m_pending = false;
    auto *watcher = new QFutureWatcher<MediaPalette>(this);
    connect(watcher, &QFutureWatcher<MediaPalette>::finished, this, [this, watcher] {
        watcher->deleteLater();
        if (m_pending) {
            startExtraction();
            return;
        }
        m_running = false;
        const auto palette = watcher->result();
        if (applyPalette(palette.primary, palette.onPrimary, palette.track))
            emit paletteChanged();
    });
    // The worker can outlive the QML engine; only the watcher references this plugin.
    const auto extract = [url = m_artUrl, fallback = m_fallback] {
        return MediaPaletteBackend::extract(url, fallback);
    };
    watcher->setFuture(QtConcurrent::run(extract));
}

bool MediaPalettePlugin::applyPalette(const QColor &primary, const QColor &onPrimary, const QColor &track)
{
    if (m_primary == primary && m_onPrimary == onPrimary && m_track == track) {
        return false;
    }

    m_primary = primary;
    m_onPrimary = onPrimary;
    m_track = track;
    return true;
}

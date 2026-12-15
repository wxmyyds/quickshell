#include "media_palette_backend.h"
#include "media_palette_plugin.h"

#include <QImage>
#include <QTemporaryDir>
#include <QtTest>

class MediaPaletteTest : public QObject {
    Q_OBJECT
  private slots:
    void retriesSameUrlAfterMissingOrReplacedCover()
    {
        QTemporaryDir directory;
        QVERIFY(directory.isValid());
        const auto path = directory.filePath("cover.bmp");
        const QColor fallback(Qt::green);
        MediaPalettePlugin plugin;
        plugin.extract(path, fallback);
        QTRY_COMPARE(plugin.primary(), MediaPaletteBackend::fallbackPalette(fallback).primary);

        QImage cover(16, 16, QImage::Format_RGB32);
        for (const auto color : {Qt::red, Qt::blue}) {
            cover.fill(color);
            QVERIFY(cover.save(path));
            const auto expected = MediaPaletteBackend::extract(path, fallback);
            QVERIFY(expected.primary != plugin.primary());
            plugin.extract(path, fallback);
            QTRY_COMPARE(plugin.primary(), expected.primary);
            QCOMPARE(plugin.onPrimary(), expected.onPrimary);
            QCOMPARE(plugin.track(), expected.track);
        }
    }
    void publishesOnlyLatestRequest()
    {
        MediaPalettePlugin plugin;
        QSignalSpy changes(&plugin, &MediaPalettePlugin::paletteChanged);
        plugin.extract({}, Qt::red);
        plugin.extract({}, Qt::green);
        plugin.extract({}, Qt::blue);
        QTRY_COMPARE(plugin.primary(), MediaPaletteBackend::fallbackPalette(Qt::blue).primary);
        QCOMPARE(changes.count(), 1);
    }
};
QTEST_GUILESS_MAIN(MediaPaletteTest)
#include "media_palette_test.moc"

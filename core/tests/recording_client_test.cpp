#include "recording_client.h"
#include <QFile>
#include <QTemporaryDir>
#include <QtTest>

class RecordingClientTest : public QObject {
    Q_OBJECT
  private slots:
    void shellRegionCapture()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        QVERIFY(QFile::link(qEnvironmentVariable("CLAVIS_TEST_RECORDER"), dir.filePath("clavis-recording")));
        const auto fixture = qEnvironmentVariable("CLAVIS_TEST_MEDIA");
        for (const auto *name : {"gpu-screen-recorder", "ffmpeg"})
            QVERIFY(QFile::copy(fixture, dir.filePath(name)));
        for (const auto *name : {"HOME", "XDG_CONFIG_HOME", "XDG_RUNTIME_DIR", "PATH"})
            qputenv(name, QFile::encodeName(dir.path()));

        RecordingClient screen("record", nullptr);
        QSignalSpy saved(&screen, &RecordingClient::saved);
        QSignalSpy failed(&screen, &RecordingClient::failed);
        QTRY_COMPARE(screen.session().value("state").toString(), "idle");
        const QString geometry = "640x480+-20+0";
        for (const QString type : {"video", "gif"}) {
            QVERIFY(screen.start({"--type", type, "--target", "region", "--geometry", geometry}));
            QTRY_COMPARE(screen.session().value("state").toString(), "recording");
            QCOMPARE(screen.session().value("target").toMap().value("geometry").toString(), geometry);
            QVERIFY(screen.stop());
            QTRY_COMPARE(saved.size(), 1);
            QTRY_VERIFY(screen.pending().isEmpty());
            QCOMPARE(screen.session().value("state").toString(), "completed");
            QFile output(saved.takeFirst().first().toString());
            QVERIFY(output.open(QIODevice::ReadOnly));
            QCOMPARE(output.readAll(), type == "gif" ? QByteArray("GIF89a") : QByteArray("video"));
            QVERIFY(failed.isEmpty());
        }
    }
};
QTEST_GUILESS_MAIN(RecordingClientTest)
#include "recording_client_test.moc"

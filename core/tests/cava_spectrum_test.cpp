#include "audio_collector.h"
#include "cava_provider.h"

#include <QTemporaryDir>
#include <QtTest>
#include <algorithm>
#include <array>
#include <cmath>
#include <fftw3.h>

// Exercise FFTW's documented null-plan result. For normal requests use its rank-one planner.
static bool rejectPlans = false;
extern "C" fftw_plan fftw_plan_dft_r2c_1d(int n, double *in, fftw_complex *out, unsigned flags)
{
    return rejectPlans ? nullptr : fftw_plan_dft_r2c(1, &n, in, out, flags);
}

class CavaSpectrumTest : public QObject {
    Q_OBJECT

  private slots:
    void recoversFromUnsupportedBarCount()
    {
        CavaProvider spectrum;
        // Even the full FFT bin count cannot fit when the lowest frequencies are excluded.
        for (const int bars : {4096, 2049}) {
            spectrum.setBars(bars);
            QVERIFY(!spectrum.available());
            QVERIFY(spectrum.values().isEmpty());
            spectrum.setBars(45);
            QVERIFY(spectrum.available());
            QCOMPARE(spectrum.values(), QVector<double>(45, 0.0));
        }
    }

    void recoversFromUnavailablePlanner()
    {
        CavaProvider spectrum;
        QVERIFY(spectrum.available());
        rejectPlans = true;
        spectrum.setBars(30);
        rejectPlans = false;
        QVERIFY(!spectrum.available());
        QVERIFY(spectrum.values().isEmpty());
        spectrum.setBars(45);
        QVERIFY(spectrum.available());
        QCOMPARE(spectrum.values(), QVector<double>(45, 0.0));
    }

    void separatesFrequenciesAcrossRestarts()
    {
        // Keep the collector off the user's audio graph. Supply periodic PCM at its public input.
        QTemporaryDir runtime;
        QVERIFY(runtime.isValid());
        qputenv("PIPEWIRE_RUNTIME_DIR", runtime.path().toUtf8());
        qputenv("PIPEWIRE_REMOTE", "clavis-spectrum-test");
        CavaProvider spectrum;
        QCOMPARE(spectrum.bars(), 45);
        QVERIFY(spectrum.available());
        for (const int cycles : {3, 64}) {
            spectrum.setActive(true);
            QCOMPARE(spectrum.values(), QVector<double>(45, 0.0));
            std::array<int16_t, AudioCollector::ChunkSize> samples;
            for (size_t i = 0; i < samples.size(); ++i) {
                const double phase = 2 * M_PI * cycles * i / samples.size();
                samples[i] = static_cast<int16_t>(16000 * std::sin(phase));
            }
            AudioCollector::instance().loadSamples(samples.data(), samples.size());
            const auto peakInBand = [&] {
                const auto bars = spectrum.values();
                const auto peak = std::max_element(bars.begin(), bars.end());
                return peak != bars.end() && *peak > 0 && (peak - bars.begin() < 22) == (cycles == 3);
            };
            QTRY_VERIFY(peakInBand());
            for (const double value : spectrum.values())
                QVERIFY(value >= 0 && value <= 1);
            spectrum.setActive(false);
            QCOMPARE(spectrum.values(), QVector<double>(45, 0.0));
        }
        spectrum.setBars(0);
        QVERIFY(!spectrum.available());
        QVERIFY(spectrum.values().isEmpty());
        spectrum.setBars(12);
        QVERIFY(spectrum.available());
        QCOMPARE(spectrum.values(), QVector<double>(12, 0.0));
    }
};

QTEST_GUILESS_MAIN(CavaSpectrumTest)
#include "cava_spectrum_test.moc"

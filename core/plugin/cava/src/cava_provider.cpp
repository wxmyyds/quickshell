#include "cava_provider.h"

#include "audio_collector.h"
#include "cavacore.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <QDebug>
#include <mutex>

namespace {
const char *planError(const cava_plan *plan)
{
    if (!plan)
        return "no plan allocated";
    if (plan->status != 0)
        return plan->error_message;
    // Upstream reports only parameter errors, not failed transforms or empty bands.
    if (!plan->p_bass_l || !plan->p_l)
        return "FFTW could not create the mono transforms";
    for (int i = 0; i < plan->number_of_bars; ++i) {
        if (!std::isfinite(plan->eq[i]))
            return "not enough frequency bins for the requested bands";
    }
    return nullptr;
}

// QML engines can overlap during reload, but the PipeWire collector is process-wide.
void setCollectorActive(bool active)
{
    static std::mutex mutex;
    static int users = 0;
    const std::lock_guard lock(mutex);
    if (active) {
        if (++users == 1)
            AudioCollector::instance().start();
    } else if (--users == 0) {
        AudioCollector::instance().stop();
    }
}
} // namespace

CavaProvider::CavaProvider(QObject *parent) : QObject(parent), m_input(AudioCollector::ChunkSize, 0.0)
{
    m_timer.setInterval(static_cast<int>(AudioCollector::ChunkSize * 1000.0 / AudioCollector::SampleRate));
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, &CavaProvider::process);
    rebuildCava();
}

CavaProvider::~CavaProvider()
{
    if (m_active)
        setCollectorActive(false);
    destroyCava();
}

bool CavaProvider::active() const { return m_active; }

void CavaProvider::setActive(bool active)
{
    if (m_active == active)
        return;

    m_active = active;
    setCollectorActive(active);
    if (active) {
        m_timer.start();
        rebuildCava();
    } else {
        m_timer.stop();
        resetValues();
    }
    emit activeChanged();
}

bool CavaProvider::available() const { return m_plan != nullptr; }
int CavaProvider::bars() const { return m_bars; }

void CavaProvider::setBars(int bars)
{
    bars = std::max(0, bars);
    if (m_bars == bars)
        return;

    m_bars = bars;
    rebuildCava();
    emit barsChanged();
}

QVector<double> CavaProvider::values() const { return m_values; }

void CavaProvider::process()
{
    if (!m_active || !m_plan || m_bars <= 0)
        return;

    const int count =
        static_cast<int>(AudioCollector::instance().readChunk(m_input.data(), AudioCollector::ChunkSize));
    cava_execute(m_input.data(), count, m_output.data(), m_plan);

    QVector<double> next(m_bars, 0.0);
    const double falloff = 1.0 / 1.5;
    double carry = 0.0;

    for (int i = 0; i < m_bars; ++i) {
        carry = std::max(m_output[i], carry * falloff);
        next[i] = carry;
    }

    carry = 0.0;
    for (int i = m_bars - 1; i >= 0; --i) {
        carry = std::max(m_output[i], carry * falloff);
        next[i] = std::max(next[i], carry);
    }

    if (next != m_values) {
        m_values = next;
        emit valuesChanged();
    }
}

void CavaProvider::rebuildCava()
{
    const bool wasAvailable = available();
    destroyCava();
    if (m_bars > 0) {
        m_plan = cava_init(m_bars, AudioCollector::SampleRate, 1, 1, 0.85, 50, 10000);
        if (const char *reason = planError(m_plan)) {
            qWarning() << "[ClavisCava] Failed to initialise spectrum:" << reason;
            destroyCava();
        }
    }

    m_output.fill(0.0, available() ? m_bars : 0);
    resetValues();
    if (wasAvailable != available())
        emit availableChanged();
}

void CavaProvider::destroyCava()
{
    if (!m_plan)
        return;
    // Parameter errors precede buffer allocation. The caller always owns the plan itself.
    if (m_plan->status == 0)
        cava_destroy(m_plan);
    std::free(m_plan);
    m_plan = nullptr;
}

void CavaProvider::resetValues()
{
    QVector<double> zeroes(m_output.size(), 0.0);
    if (m_values == zeroes)
        return;
    m_values = zeroes;
    emit valuesChanged();
}

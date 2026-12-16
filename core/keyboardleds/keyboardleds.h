#pragma once

#include <QJsonObject>
#include <QMap>
#include <QString>

#include <linux/input.h>

namespace Keyboard {

constexpr unsigned long lockMask = (1UL << LED_CAPSL) | (1UL << LED_NUML);

QJsonObject failure(bool watch, const QString &code, const QString &message);

class Leds {
  public:
    void snapshot(const QString &path, unsigned long bits);
    void unavailable(const QString &path, const QString &message);
    // True requests an authoritative EVIOCGLED snapshot after lost events.
    [[nodiscard]] bool consume(const QString &path, const input_event &event);
    QJsonObject status() const;
    QJsonObject nextEvent();

  private:
    struct Device {
        unsigned long bits = 0;
        bool dropped = false;
    };
    QMap<QString, Device> m_devices;
    QJsonObject m_errors;
    QJsonObject m_previous;
    bool m_snapshotPending = true;

    QJsonObject report(bool watch) const;
};

} // namespace Keyboard

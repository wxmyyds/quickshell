#include "keyboardleds.h"

namespace Keyboard {

static QJsonObject envelope(bool watch, QJsonValue error, unsigned long bits = 0)
{
    const bool available = error.isNull();
    return {{"schemaVersion", 1},
            {"command", watch ? "keyboard.watch" : "keyboard.status"},
            {"event", "snapshot"},
            {"ok", available},
            {"available", available},
            {"capsLock", available ? QJsonValue(bool(bits & (1UL << LED_CAPSL))) : QJsonValue()},
            {"numLock", available ? QJsonValue(bool(bits & (1UL << LED_NUML))) : QJsonValue()},
            {"error", error}};
}

QJsonObject failure(bool watch, const QString &code, const QString &message)
{
    return envelope(watch, QJsonObject{{"code", code}, {"message", message}});
}

void Leds::snapshot(const QString &path, unsigned long bits)
{
    m_devices.insert(path, Device{bits & lockMask, false});
    m_errors.remove(path);
    m_snapshotPending = true;
}

void Leds::unavailable(const QString &path, const QString &message)
{
    m_devices.remove(path);
    m_errors.insert(path, message);
    m_snapshotPending = true;
}

bool Leds::consume(const QString &path, const input_event &event)
{
    if (event.type != EV_LED && event.type != EV_SYN)
        return false;
    auto device = m_devices.find(path);
    if (device == m_devices.end())
        return false;
    if (device->dropped)
        return event.type == EV_SYN && event.code == SYN_REPORT;
    if (event.type == EV_SYN) {
        if (event.code == SYN_DROPPED)
            device->dropped = true;
    } else if (event.code == LED_CAPSL || event.code == LED_NUML) {
        const auto bit = 1UL << event.code;
        if (event.value)
            device->bits |= bit;
        else
            device->bits &= ~bit;
    }
    return false;
}

QJsonObject Leds::report(bool watch) const
{
    if (!m_errors.isEmpty()) {
        return envelope(watch, QJsonObject{{"code", "keyboard_device_unavailable"},
                                           {"message", "Cannot read all keyboard LED devices"},
                                           {"details", QJsonObject{{"devices", m_errors}}}});
    }
    if (m_devices.isEmpty())
        return failure(watch, "keyboard_device_unavailable", "No readable keyboard LED devices");
    unsigned long combined = 0;
    for (const auto &device : m_devices)
        combined |= device.bits;
    return envelope(watch, QJsonValue(), combined);
}

QJsonObject Leds::status() const { return report(false); }

QJsonObject Leds::nextEvent()
{
    auto current = report(true);
    if (!m_snapshotPending && current == m_previous)
        return {};
    // Compare canonical snapshots, not the event label sent to the OSD.
    m_previous = current;
    if (!m_snapshotPending)
        current.insert("event", "changed");
    m_snapshotPending = false;
    return current;
}

} // namespace Keyboard

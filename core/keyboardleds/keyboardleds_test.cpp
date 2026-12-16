#include "keyboardleds.h"

#include <QDebug>

namespace {

input_event event(unsigned short type, unsigned short code, int value)
{
    input_event result{};
    result.type = type;
    result.code = code;
    result.value = value;
    return result;
}

void check(bool condition, const char *description)
{
    if (!condition)
        qFatal("%s", description);
}

void aggregateAndChanges()
{
    Keyboard::Leds leds;
    leds.snapshot("first", 1UL << LED_CAPSL);
    leds.snapshot("second", 1UL << LED_NUML);
    QJsonObject expected{{"schemaVersion", 1}, {"command", "keyboard.status"},
                         {"ok", true},         {"event", "snapshot"},
                         {"available", true},  {"capsLock", true},
                         {"numLock", true},    {"error", QJsonValue()}};
    check(leds.status() == expected, "status must combine LEDs across devices");
    expected.insert("command", "keyboard.watch");
    check(leds.nextEvent() == expected, "watch must establish a baseline");
    check(!leds.consume("first", event(EV_KEY, KEY_CAPSLOCK, 0)), "keys must not request a snapshot");
    check(!leds.consume("second", event(EV_LED, LED_SCROLLL, 1)), "ignore unrelated LEDs");
    check(leds.nextEvent().isEmpty(), "non-lock input must not affect lock state");
    check(!leds.consume("second", event(EV_LED, LED_CAPSL, 1)), "normal events do not resync");
    check(!leds.consume("first", event(EV_LED, LED_CAPSL, 0)), "a second device still has Caps Lock on");
    check(leds.nextEvent().isEmpty(), "no notification for unchanged aggregate");
    check(!leds.consume("second", event(EV_LED, LED_CAPSL, 0)), "regular toggle");
    expected.insert("event", "changed");
    expected.insert("capsLock", false);
    check(leds.nextEvent() == expected, "last device turning off must announce exactly one change");
    check(!leds.consume("second", event(EV_LED, LED_CAPSL, 0)) && leds.nextEvent().isEmpty(),
          "identical LED updates must not emit duplicate changes");
    leds.snapshot("second", 1UL << LED_NUML);
    expected.insert("event", "snapshot");
    check(leds.nextEvent() == expected, "even unchanged resyncs must establish a new baseline");
}

void unavailableAndRecovery()
{
    Keyboard::Leds leds;
    const auto empty = leds.nextEvent();
    check(empty.value("available") == false &&
              empty.value("error").toObject().value("code") == "keyboard_device_unavailable",
          "no devices must be unavailable");
    leds.snapshot("a", Keyboard::lockMask);
    leds.unavailable("b", "Permission denied");
    const auto denied = leds.nextEvent();
    check(denied.value("ok") == false && denied.value("available") == false &&
              denied.value("capsLock").isNull() && denied.value("numLock").isNull(),
          "one inaccessible device makes the whole state unknown");
    check(denied.value("error").toObject().value("details").toObject().value("devices").toObject().value(
              "b") == "Permission denied",
          "preserve device diagnostics");
    leds.snapshot("b", 0);
    const auto recovered = leds.nextEvent();
    check(recovered.value("event") == "snapshot" && recovered.value("available") == true &&
              recovered.value("capsLock") == true && recovered.value("error").isNull(),
          "permission recovery must replace the baseline");
}

void droppedFrame()
{
    Keyboard::Leds leds;
    leds.snapshot("a", 1UL << LED_CAPSL);
    leds.nextEvent();
    check(!leds.consume("a", event(EV_SYN, SYN_DROPPED, 0)), "wait for a report after loss");
    check(!leds.consume("a", event(EV_LED, LED_CAPSL, 0)), "discard deltas during loss");
    check(leds.nextEvent().isEmpty(), "discarded deltas must not toggle the OSD");
    check(leds.consume("a", event(EV_SYN, SYN_REPORT, 0)), "request an authoritative state");
    leds.snapshot("a", 1UL << LED_NUML);
    const auto recovered = leds.nextEvent();
    check(recovered.value("event") == "snapshot" && recovered.value("capsLock") == false &&
              recovered.value("numLock") == true,
          "lost-frame recovery must be a snapshot, not a toggle");
    check(!leds.consume("a", event(EV_LED, LED_NUML, 0)) && leds.nextEvent().value("event") == "changed",
          "resume normal LED changes after recovery");
}

} // namespace

int main()
{
    aggregateAndChanges();
    unavailableAndRecovery();
    droppedFrame();
}

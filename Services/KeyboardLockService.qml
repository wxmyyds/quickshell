pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // supported remembers a trusted source only across transport reconnects.
    // UI visibility always follows available, never cached support or LED values.
    property bool supported: false
    property string state: "connecting"
    readonly property bool available: state === "ready"
    property var capsLock: null
    property var numLock: null
    property var error: null
    property bool _hasSnapshot: false
    property int _reconnectAttempts: 0

    signal lockStateChanged
    signal availabilityChanged

    function unavailable(code, message, nextState) {
        state = nextState || "unavailable";
        if (state !== "reconnecting")
            supported = false;
        capsLock = null;
        numLock = null;
        _hasSnapshot = false;
        error = {
            code: code,
            message: message
        };
        availabilityChanged();
    }

    function consume(line) {
        let value;
        try {
            value = JSON.parse(line);
        } catch (_) {
            unavailable("keyboard_protocol_invalid", "Invalid keyboard JSONL");
            return;
        }
        if (!value || value.schemaVersion !== 1 || value.command !== "keyboard.watch" || typeof value.ok
                !== "boolean" || typeof value.available !== "boolean" || (value.event !== "snapshot"
                                                                          && value.event !== "changed") || (
                    value.available && (!value.ok || value.error !== null || typeof value.capsLock
                                        !== "boolean" || typeof value.numLock !== "boolean")) || (
                    !value.available && (value.ok || !value.error || typeof value.error.code !== "string"
                                         || typeof value.error.message !== "string" || value.capsLock
                                         !== null || value.numLock !== null))) {
            unavailable("keyboard_protocol_invalid", "Unsupported keyboard response");
            return;
        }
        const snapshot = value.event === "snapshot" || !_hasSnapshot || !available;
        const changed = capsLock !== value.capsLock || numLock !== value.numLock;
        supported = value.available;
        state = value.available ? "ready" : "unavailable";
        capsLock = value.capsLock;
        numLock = value.numLock;
        error = value.error;
        _hasSnapshot = available;
        if (!available) {
            availabilityChanged();
            return;
        }
        if (snapshot) {
            // Establish an OSD baseline without announcing a toggle.
            availabilityChanged();
        } else if (changed) {
            lockStateChanged();
        }
    }

    function disconnected() {
        if (stream.running || reconnect.running)
            return;
        const retry = _reconnectAttempts < 3;
        const code = stream.startedOk ? "keyboard_backend_disconnected" : "keyboard_dependency_unavailable";
        const message = stream.startedOk ? "Keyboard backend exited" : "Cannot start clavis-keyboard";
        unavailable(error ? error.code : code, error ? error.message : message, retry ? "reconnecting" :
                                                                                        "unavailable");
        if (retry) {
            _reconnectAttempts += 1;
            reconnect.start();
        }
    }

    Component.onCompleted: stream.running = true

    Process {
        id: stream
        command: ["clavis-keyboard", "watch", "--format", "jsonl"]
        stdout: SplitParser {
            onRead: data => root.consume(data)
        }
        property bool startedOk: false
        onStarted: startedOk = true
        onExited: Qt.callLater(root.disconnected)
        // Failed starts can leave running=false without an exited signal.
        onRunningChanged: {
            if (!running && !startedOk)
                Qt.callLater(root.disconnected);
        }
    }

    // Only reconnect a stopped process; silence on a healthy stream is normal.
    Timer {
        id: reconnect
        interval: 1000 * root._reconnectAttempts
        onTriggered: {
            stream.startedOk = false;
            stream.running = true;
        }
    }
}

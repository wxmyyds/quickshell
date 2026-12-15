pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common

Singleton {
    id: root

    // Policy defaults intentionally avoid automatic suspend and brightness changes.
    // Every stage remains independently configurable through configureStage().
    property bool policyEnabled: true
    property bool dimEnabled: false
    property real dimTimeout: 300
    property bool dimRespectInhibitors: true
    property real dimFraction: 0.35

    property bool lockEnabled: true
    property real lockTimeout: 600
    property bool lockRespectInhibitors: true

    property bool displayOffEnabled: true
    property real displayOffTimeout: 900
    property bool displayOffRespectInhibitors: true

    property bool suspendEnabled: false
    property real suspendTimeout: 1800
    property bool suspendRespectInhibitors: true

    readonly property string policyConfigDir: Paths.configHome
    readonly property string policyConfigPath: policyConfigDir + "/idle-policy.json"
    readonly property bool policyReady: policyFile.writable && !policyLoading && policyLoaded
    // One-shot gate: IdleMonitors must not create notifications until the policy
    // has been loaded once with its final values. Unlike policyReady it never
    // flips again, so a later policy reload cannot destroy and recreate the
    // notifications (quickshell bug #938 can drop isIdle, and a bindable merge
    // may leave a monitor without any notification at all).
    property bool policyLoaded: false
    property bool policyLoading: true

    property bool inhibited: false
    property bool dimmed: false
    property bool displaysOff: false
    readonly property bool busy: lockPending || displayPowerProcess.running || suspendProcess.running
    property string lastError: ""

    readonly property var stages: [
        {
            "name": "dim",
            "enabled": dimEnabled,
            "timeout": dimTimeout,
            "respectInhibitors": dimRespectInhibitors,
            "active": dimMonitor.isIdle
        },
        {
            "name": "lock",
            "enabled": lockEnabled,
            "timeout": lockTimeout,
            "respectInhibitors": lockRespectInhibitors,
            "active": lockMonitor.isIdle
        },
        {
            "name": "displayOff",
            "enabled": displayOffEnabled,
            "timeout": displayOffTimeout,
            "respectInhibitors": displayOffRespectInhibitors,
            "active": displayOffMonitor.isIdle
        },
        {
            "name": "suspend",
            "enabled": suspendEnabled,
            "timeout": suspendTimeout,
            "respectInhibitors": suspendRespectInhibitors,
            "active": suspendMonitor.isIdle
        }
    ]

    property bool lockPending: false
    property bool _desiredDisplaysOff: false
    property bool _displayCommandTargetOff: false
    property var _savedBrightness: ({})

    signal operationStarted(string operation)
    signal operationSucceeded(string operation)
    signal operationFailed(string operation, string message)
    signal lockRequested

    function setInhibited(value) {
        if (!root.policyReady)
            return;
        const requested = !!value;
        if (root.inhibited === requested)
            return;

        root.lastError = "";
        root.operationStarted("set-inhibited");
        root.inhibited = requested;
        root.savePolicy("set-inhibited");
    }

    function toggleInhibited() {
        root.setInhibited(!root.inhibited);
    }

    function toggle() {
        root.toggleInhibited();
    }

    function setPolicyEnabled(value) {
        if (!root.policyReady)
            return;
        const requested = !!value;
        if (root.policyEnabled === requested)
            return;
        root.lastError = "";
        root.operationStarted("set-policy-enabled");
        root.policyEnabled = requested;
        root.savePolicy("set-policy-enabled");
    }

    function setDimFraction(value) {
        if (!root.policyReady)
            return;
        const requested = Math.max(0.05, Math.min(1, Number(value || 0)));
        if (Math.abs(root.dimFraction - requested) < 0.0001)
            return;
        root.lastError = "";
        root.operationStarted("set-dim-fraction");
        root.dimFraction = requested;
        root.savePolicy("set-dim-fraction");
    }

    function configureStage(stage, enabled, timeout, respectInhibitors = true) {
        if (!root.policyReady)
            return;
        const name = String(stage || "");
        if (["dim", "lock", "displayOff", "suspend"].indexOf(name) === -1) {
            root.lastError = qsTr("Unknown idle stage: %1").arg(name);
            root.operationFailed("configure-stage", root.lastError);
            return;
        }

        const normalizedTimeout = Math.max(0, Number(timeout || 0));
        root.lastError = "";
        root.operationStarted("configure-stage");
        root[name + "Enabled"] = !!enabled;
        root[name + "Timeout"] = normalizedTimeout;
        root[name + "RespectInhibitors"] = !!respectInhibitors;
        root.savePolicy("configure-stage");
    }

    function _policyDefaults() {
        return {
            "inhibited": false,
            "policyEnabled": true,
            "dimEnabled": false,
            "dimTimeout": 300,
            "dimRespectInhibitors": true,
            "dimFraction": 0.35,
            "lockEnabled": true,
            "lockTimeout": 600,
            "lockRespectInhibitors": true,
            "displayOffEnabled": true,
            "displayOffTimeout": 900,
            "displayOffRespectInhibitors": true,
            "suspendEnabled": false,
            "suspendTimeout": 1800,
            "suspendRespectInhibitors": true
        };
    }

    function _policyBool(data, key, fallback) {
        return typeof data[key] === "boolean" ? data[key] : fallback;
    }

    function _policyNumber(data, key, fallback, minimum, maximum) {
        const value = Number(data[key]);
        if (!Number.isFinite(value))
            return fallback;
        return Math.max(minimum, Math.min(maximum, value));
    }

    function validatePolicy(data) {
        const defaults = root._policyDefaults();
        for (const key of Object.keys(defaults)) {
            const value = data[key];
            if (value === undefined)
                continue;
            if (typeof defaults[key] === "boolean") {
                if (typeof value !== "boolean")
                    return "Invalid switch: " + key;
            } else if (!(typeof value === "number" || (typeof value === "string" && value.trim())) || !Number.isFinite(Number(
                                                                                                                           value))) {
                return "Invalid number: " + key;
            }
        }
        return "";
    }

    function loadPolicy(data) {
        const values = data && typeof data === "object" ? data : {};
        const defaults = root._policyDefaults();
        root.policyLoading = true;
        root.inhibited = root._policyBool(values, "inhibited", defaults.inhibited);
        root.policyEnabled = root._policyBool(values, "policyEnabled", defaults.policyEnabled);
        root.dimEnabled = root._policyBool(values, "dimEnabled", defaults.dimEnabled);
        root.dimTimeout = root._policyNumber(values, "dimTimeout", defaults.dimTimeout, 0, 86400);
        root.dimRespectInhibitors = root._policyBool(values, "dimRespectInhibitors",
                                                     defaults.dimRespectInhibitors);
        root.dimFraction = root._policyNumber(values, "dimFraction", defaults.dimFraction, 0.05, 1);
        root.lockEnabled = root._policyBool(values, "lockEnabled", defaults.lockEnabled);
        root.lockTimeout = root._policyNumber(values, "lockTimeout", defaults.lockTimeout, 0, 86400);
        root.lockRespectInhibitors = root._policyBool(values, "lockRespectInhibitors",
                                                      defaults.lockRespectInhibitors);
        root.displayOffEnabled = root._policyBool(values, "displayOffEnabled", defaults.displayOffEnabled);
        root.displayOffTimeout = root._policyNumber(values, "displayOffTimeout", defaults.displayOffTimeout, 0,
                                                    86400);
        root.displayOffRespectInhibitors = root._policyBool(values, "displayOffRespectInhibitors",
                                                            defaults.displayOffRespectInhibitors);
        root.suspendEnabled = root._policyBool(values, "suspendEnabled", defaults.suspendEnabled);
        root.suspendTimeout = root._policyNumber(values, "suspendTimeout", defaults.suspendTimeout, 0, 86400);
        root.suspendRespectInhibitors = root._policyBool(values, "suspendRespectInhibitors",
                                                         defaults.suspendRespectInhibitors);
        root.policyLoading = false;
    }

    function policyJson() {
        return {
            "inhibited": root.inhibited,
            "policyEnabled": root.policyEnabled,
            "dimEnabled": root.dimEnabled,
            "dimTimeout": root.dimTimeout,
            "dimRespectInhibitors": root.dimRespectInhibitors,
            "dimFraction": root.dimFraction,
            "lockEnabled": root.lockEnabled,
            "lockTimeout": root.lockTimeout,
            "lockRespectInhibitors": root.lockRespectInhibitors,
            "displayOffEnabled": root.displayOffEnabled,
            "displayOffTimeout": root.displayOffTimeout,
            "displayOffRespectInhibitors": root.displayOffRespectInhibitors,
            "suspendEnabled": root.suspendEnabled,
            "suspendTimeout": root.suspendTimeout,
            "suspendRespectInhibitors": root.suspendRespectInhibitors
        };
    }

    function savePolicy(operation) {
        if (!root.policyReady)
            return;
        policyFile.setText(JSON.stringify(root.policyJson(), null, 2));
        policyFile.waitForJob();
        if (policyFile.failure) {
            root.lastError = qsTr("Could not save idle settings: %1").arg(policyFile.failure);
            root.operationFailed(operation, root.lastError);
        } else {
            root.operationSucceeded(operation);
        }
    }

    function _monitorEnabled(stageEnabled, timeout, respectInhibitors) {
        // quickshell's IdleMonitor loses its isIdle subscription whenever the
        // underlying ext_idle_notification_v1 is destroyed and recreated at the
        // same address (upstream bug #938, fix #1097 not yet merged). Clavis'
        // policy loads asynchronously, so every stage would otherwise be created
        // with default values and immediately recreated with the user's values,
        // leaving isIdle permanently false and lock/display-off/suspend dead.
        // Gate creation behind the one-shot policyLoaded flag, and let
        // scheduleRecycle() force a clean recreation on later config changes.
        return root.policyLoaded && root.policyEnabled && stageEnabled && timeout > 0 && !(respectInhibitors
                                                                                           && root.inhibited);
    }

    function scheduleRecycle(monitor) {
        // Toggle the stage's IdleMonitor enabled=false -> true so its
        // notification is destroyed and recreated with the new timeout/
        // respectInhibitors. bNotification transitions through null, forcing the
        // isIdle binding to re-subscribe on the new object even when the
        // compositor reuses the same heap address.
        if (!root.policyLoaded)
            return;
        monitor.recycle = true;
        Qt.callLater(() => {
            monitor.recycle = false;
        });
    }

    function _setDimmed(value) {
        const requested = !!value;
        if (root.dimmed === requested)
            return;

        if (requested) {
            const saved = Object.assign({}, root._savedBrightness);
            for (const monitor of Brightness.monitors) {
                if (!monitor || !monitor.screen || !monitor.ready)
                    continue;
                const name = monitor.screenName;
                if (saved[name] === undefined)
                    saved[name] = Number(monitor.brightness);
                Brightness.setBrightnessForScreen(monitor.screen, Math.max(0.05, saved[name]
                                                                           * root.dimFraction));
            }
            root._savedBrightness = saved;
            root.dimmed = true;
            return;
        }

        root.restoreDimmedBrightness();
    }

    function restoreDimmedBrightness() {
        root.dimmed = false;
        const remaining = Object.assign({}, root._savedBrightness);
        for (const monitor of Brightness.monitors) {
            if (!monitor || !monitor.screen || !monitor.ready || remaining[monitor.screenName] === undefined)
                continue;
            Brightness.setBrightnessForScreen(monitor.screen, Number(remaining[monitor.screenName]), true);
            delete remaining[monitor.screenName];
        }
        // Outputs may disappear while asleep. Keep their snapshots until the
        // replacement monitor has finished reading its initial brightness.
        root._savedBrightness = remaining;
    }

    Connections {
        target: Brightness

        function onMonitorReady(monitor) {
            if (!root.dimmed)
                root.restoreDimmedBrightness();
        }
    }

    function _requestLock() {
        if (root.lockPending)
            return;
        root.lastError = "";
        root.lockPending = true;
        root.operationStarted("lock");
        root.lockRequested();
    }

    function reportLockResult(result) {
        if (!root.lockPending)
            return;
        root.lockPending = false;
        if (result === "LOCKED" || result === "ALREADY_LOCKED") {
            root.operationSucceeded("lock");
            return;
        }
        root.lastError = qsTr("Lock-screen request failed: %1").arg(String(result || "unknown"));
        root.operationFailed("lock", root.lastError);
    }

    function _setDisplaysOff(value) {
        root._desiredDisplaysOff = !!value;
        if (displayPowerProcess.running)
            return;
        if (root.displaysOff === root._desiredDisplaysOff)
            return;

        root._displayCommandTargetOff = root._desiredDisplaysOff;
        root.lastError = "";
        root.operationStarted(root._displayCommandTargetOff ? "display-off" : "display-on");
        displayPowerProcess.exec(["niri", "msg", "action", root._displayCommandTargetOff
                                  ? "power-off-monitors" : "power-on-monitors"]);
    }

    function _requestSuspend() {
        if (suspendProcess.running)
            return;
        root.lastError = "";
        root.operationStarted("suspend");
        suspendProcess.exec(["systemctl", "suspend"]);
    }

    IdleInhibitorSurface {
        id: inhibitorSurface
    }

    IdleInhibitor {
        window: inhibitorSurface
        enabled: root.inhibited
    }

    IdleMonitor {
        id: dimMonitor
        property bool recycle: false
        timeout: Math.max(1, root.dimTimeout)
        respectInhibitors: root.dimRespectInhibitors
        enabled: root._monitorEnabled(root.dimEnabled, root.dimTimeout, root.dimRespectInhibitors) && !recycle

        onTimeoutChanged: root.scheduleRecycle(dimMonitor)
        onRespectInhibitorsChanged: root.scheduleRecycle(dimMonitor)

        onIsIdleChanged: root._setDimmed(isIdle)
    }

    IdleMonitor {
        id: lockMonitor
        property bool recycle: false
        timeout: Math.max(1, root.lockTimeout)
        respectInhibitors: root.lockRespectInhibitors
        enabled: root._monitorEnabled(root.lockEnabled, root.lockTimeout, root.lockRespectInhibitors) &&
                 !recycle

        onTimeoutChanged: root.scheduleRecycle(lockMonitor)
        onRespectInhibitorsChanged: root.scheduleRecycle(lockMonitor)

        onIsIdleChanged: {
            if (isIdle)
                root._requestLock();
        }
    }

    IdleMonitor {
        id: displayOffMonitor
        property bool recycle: false
        timeout: Math.max(1, root.displayOffTimeout)
        respectInhibitors: root.displayOffRespectInhibitors
        enabled: root._monitorEnabled(root.displayOffEnabled, root.displayOffTimeout,
                                      root.displayOffRespectInhibitors) && !recycle

        onTimeoutChanged: root.scheduleRecycle(displayOffMonitor)
        onRespectInhibitorsChanged: root.scheduleRecycle(displayOffMonitor)

        onIsIdleChanged: root._setDisplaysOff(isIdle)
    }

    IdleMonitor {
        id: suspendMonitor
        property bool recycle: false
        timeout: Math.max(1, root.suspendTimeout)
        respectInhibitors: root.suspendRespectInhibitors
        enabled: root._monitorEnabled(root.suspendEnabled, root.suspendTimeout,
                                      root.suspendRespectInhibitors) && !recycle

        onTimeoutChanged: root.scheduleRecycle(suspendMonitor)
        onRespectInhibitorsChanged: root.scheduleRecycle(suspendMonitor)

        onIsIdleChanged: {
            if (isIdle)
                root._requestSuspend();
        }
    }

    JsonStore {
        id: policyFile
        filePath: root.policyConfigPath
        validateDocument: root.validatePolicy
        onDocumentLoaded: parsed => {
            root.loadPolicy(parsed);
            root.policyLoaded = true;
            if (parsed.inhibited === undefined)
                root.savePolicy("initialize");
        }
        onReadFailed: reason => {
            root.lastError = qsTr("Could not load idle settings: %1").arg(reason);
        }
    }

    Process {
        id: displayPowerProcess

        onExited: exitCode => {
            const operation = root._displayCommandTargetOff ? "display-off" : "display-on";
            if (exitCode === 0) {
                root.displaysOff = root._displayCommandTargetOff;
                root.operationSucceeded(operation);
            } else {
                root.lastError = qsTr("Niri display power action failed, exit code %1").arg(exitCode);
                root.operationFailed(operation, root.lastError);
            }

            // Only dispatch a newer request. A failed operation is not a request to retry.
            if (root._displayCommandTargetOff !== root._desiredDisplaysOff)
                Qt.callLater(() => root._setDisplaysOff(root._desiredDisplaysOff));
        }
    }

    Process {
        id: suspendProcess

        onExited: exitCode => {
            if (exitCode === 0) {
                root.operationSucceeded("suspend");
                return;
            }
            root.lastError = qsTr("Suspend failed, exit code %1").arg(exitCode);
            root.operationFailed("suspend", root.lastError);
        }
    }

    onInhibitedChanged: {
        if (inhibited) {
            root._setDimmed(false);
            root._setDisplaysOff(false);
        }
    }

    Component.onDestruction: {
        root._setDimmed(false);
        if (root.displaysOff)
            Quickshell.execDetached(["niri", "msg", "action", "power-on-monitors"]);
    }
}

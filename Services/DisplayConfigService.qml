pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Clavis.Niri
import Clavis.Runtime
import qs.Common
import "../Common/functions/DisplayConfiguration.js" as Config

Singleton {
    id: root

    property var live: Niri.outputSnapshot()
    property var draft: []
    property var baseline: []
    property string revision: ""
    property string selection: ""
    property string error: ""
    property string completionNotice: ""
    property string token: ""
    property string phase: "idle"
    property int remaining: 0
    property bool identify: false
    // Keep ambiguous identities connector-bound for the current editing session.
    property var identityCollisions: []
    property string previousCombination: ""
    property string operationKind: ""
    property string statusPath: ""
    property string cleanupToken: ""
    property bool controlSent: false
    readonly property bool busy: token !== "" || cleanupToken !== "" || operation.running
    readonly property bool confirming: phase === "confirming" && !controlSent
    readonly property bool dirty: Config.canonical(Config.patches(draft)) !== Config.canonical(Config.patches(
                                                                                                   baseline))
    readonly property var selected: draft.find(r => r.key === selection) || null
    readonly property string validation: {
        const reason = Config.validation(draft);
        return reason === "last-output" ? qsTr("At least one connected display must remain enabled") : reason
                                          === "overlap" ? qsTr("Display rectangles overlap") : reason
                                                          === "mode" ? qsTr(
                                                                           "Select an available display mode") :
                                                                       "";
    }

    function clearCompletionNotice() {
        if (completionNotice !== "" && error === completionNotice)
            error = "";
        completionNotice = "";
    }
    function refresh() {
        Niri.refreshOutputs();
        NiriConfigService.refresh();
    }
    function reload(clearError) {
        if (busy)
            return;
        baseline = Config.rows(live, NiriConfigService.outputs, identityCollisions);
        draft = Config.clone(baseline);
        revision = NiriConfigService.revision;
        if (!draft.some(r => r.key === selection))
            selection = draft.length ? draft[0].key : "";
        if (clearError !== false)
            error = "";
    }
    function edit(key, field, value) {
        if (busy)
            return;
        draft = draft.map(row => {
            if (row.key !== key || !row.editable)
                return row;
            const next = Config.clone(row);
            if (value === null)
                delete next.settings[field];
            else
                next.settings[field] = value;
            return next;
        });
    }
    function forget(key) {
        if (busy)
            return;
        draft = draft.map(row => row.key === key && !row.connected ? Object.assign({}, row, {
                                                                                       deleted: true
                                                                                   }) : row);
    }
    function apply() {
        if (busy || !dirty || validation || !NiriConfigService.ready("outputs"))
            return;
        error = "";
        phase = "validating";
        invoke({
                   operation: "start",
                   revision: revision,
                   main: NiriConfigService.snapshot.main,
                   outputs: Config.changes(draft, baseline)
               });
    }
    function invoke(request) {
        if (operation.running)
            return;
        operationKind = request.operation;
        operation.command = ["env", "--", Paths.niriConfigTool, "preview", JSON.stringify(request)];
        operation.running = true;
    }
    function keep() {
        if (confirming)
            sendControl("keep");
    }
    function revert() {
        if (token && !controlSent)
            sendControl("revert");
    }
    function sendControl(command) {
        if (operation.running)
            return;
        controlSent = true;
        invoke({
                   operation: command,
                   token: token
               });
    }
    function cleanup() {
        if (!cleanupToken || operation.running)
            return;
        invoke({
                   operation: "cleanup",
                   token: cleanupToken
               });
    }
    function handleStatus(result) {
        if (result.schemaVersion !== 1 || !["validating", "applying", "confirming", "saving", "kept",
                                            "reverted"].includes(result.phase))
            throw new Error("Unsupported preview response");
        phase = result.phase;
        remaining = result.remaining || 0;
        if (phase !== "kept" && phase !== "reverted")
            return;
        cleanupToken = token;
        statusPath = "";
        token = "";
        controlSent = false;
        if (phase === "kept")
            baseline = Config.clone(draft);
        else
            draft = Config.clone(baseline);
        phase = "idle";
        error = result.error || "";
        const restoreErrors = result.restoreErrors || [];
        if (restoreErrors.length)
            error += "\n" + restoreErrors.join("\n");
        completionNotice = result.phase === "reverted" && result.error === "Changes reverted" &&
                !restoreErrors.length ? error : "";
        refresh();
        Qt.callLater(root.cleanup);
    }
    function identifyDisplays() {
        identify = true;
        identifyTimer.restart();
    }
    function recordCollisions(outputs) {
        const duplicates = outputs.filter(o => outputs.filter(other => Config.identity(other) === Config.identity(
                                                                           o)).length > 1).map(
                  Config.identity);
        const merged = identityCollisions.concat(duplicates).filter((id, index, all) => all.indexOf(id)
                                                                                        === index);
        if (JSON.stringify(merged) !== JSON.stringify(identityCollisions)) {
            identityCollisions = merged;
        }
    }
    Connections {
        target: Niri
        function onOutputsChanged() {
            const next = Niri.outputSnapshot();
            root.recordCollisions(next);
            const combination = Config.combination(next, root.identityCollisions);
            const changed = root.previousCombination !== "" && combination !== root.previousCombination;
            root.previousCombination = combination;
            root.live = next;
            if (changed && root.dirty && !root.busy) {
                root.draft = root.draft.map(row => {
                    const output = next.find(o => Config.stableKey(o, next, root.identityCollisions)
                                                  === row.key);
                    return Object.assign({}, row, {
                                             connected: !!output,
                                             live: output || null
                                         });
                });
                root.error = qsTr("Connected displays changed. Reload before applying.");
            }
            if (!root.busy && !root.dirty)
                root.reload(false);
        }
    }
    Connections {
        target: NiriConfigService
        function onSnapshotChanged() {
            if (!root.busy && !root.dirty)
                root.reload(false);
            else if (!root.busy && root.revision !== NiriConfigService.revision)
                root.error = qsTr("Configuration changed externally. Reload before applying.");
        }
    }
    Timer {
        id: identifyTimer
        interval: 3500
        onTriggered: root.identify = false
    }
    // The guard replaces the file atomically. Watch its parent as well as the current inode.
    ConfigFileWatch {
        paths: root.statusPath ? [root.statusPath] : []
        onChanged: {
            if (root.statusPath)
                statusFile.reload();
        }
    }
    FileView {
        id: statusFile
        path: root.statusPath
        printErrors: false
        onLoaded: {
            if (!root.statusPath)
                return;
            try {
                root.handleStatus(JSON.parse(text()));
            } catch (e) {
                root.error = String(e);
            }
        }
        onLoadFailed: reason => {
            if (root.statusPath)
                root.error = root.statusPath + ": " + FileViewError.toString(reason);
        }
    }
    Process {
        id: operation
        stdout: StdioCollector {
            id: response
        }
        stderr: StdioCollector {
            id: diagnostic
        }
        onExited: code => {
            try {
                const result = JSON.parse(response.text);
                if (result.schemaVersion !== 1)
                    throw new Error("Unsupported preview response");
                if (code !== 0)
                    throw new Error(result.error || diagnostic.text);
                if (root.operationKind === "start") {
                    if (!result.token || !result.statusPath || !result.statusPath.startsWith("/") ||
                            !result.statusPath.endsWith("/" + result.token + "/status.json"))
                        throw new Error("Invalid preview status path");
                    root.token = result.token;
                    root.statusPath = result.statusPath;
                }
            } catch (e) {
                root.controlSent = false;
                const reason = diagnostic.text.trim() || String(e);
                root.error = root.error ? root.error + "\n" + reason : reason;
                if (!root.token)
                    root.phase = "idle";
            }
            // A terminal status can arrive before keep/revert exits.
            if (root.operationKind === "cleanup") {
                root.cleanupToken = "";
                Qt.callLater(() => root.reload(false));
            } else if (root.cleanupToken) {
                Qt.callLater(root.cleanup);
            }
        }
    }
    Component.onCompleted: {
        recordCollisions(live);
        previousCombination = Config.combination(live, identityCollisions);
        refresh();
    }
}

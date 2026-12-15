import QtQuick
import Quickshell
import Clavis.Runtime as Runtime

Singleton {
    id: root

    required property bool audio
    required property string savedTitle
    // During development, the installed plugin may predate this QML checkout.
    readonly property var client: {
        if (typeof Runtime.RecordingClients === "undefined")
            return null;
        return audio ? Runtime.RecordingClients.audio : Runtime.RecordingClients.screen;
    }
    readonly property var session: client ? client.session : ({})
    readonly property string pending: client ? client.pending : ""
    readonly property string backendState: session.state || "idle"
    property bool selecting: false
    readonly property string state: {
        if (selecting)
            return "selecting";
        if (pending === "start")
            return "starting";
        if (audio && pending === "stop")
            return "stopping";
        return backendState;
    }
    readonly property bool isStarting: state === "starting"
    readonly property bool isRecording: state === "recording"
    readonly property bool isStopping: state === "stopping"
    readonly property bool isFinalizing: state === "finalizing"
    readonly property bool isCompleted: state === "completed"
    readonly property bool isError: state === "error"
    readonly property bool isActive: selecting || isStarting || isRecording || state === "paused"
                                     || isStopping || isFinalizing
    readonly property bool isStopPending: pending === "stop" || isStopping || isFinalizing
    readonly property string sessionId: session.sessionId || ""
    readonly property double startedAtMs: isStarting ? 0 : session.startedAtMs || 0
    readonly property double completedAtMs: isStarting ? 0 : session.completedAtMs || 0
    readonly property string outputPath: session.outputPath || ""
    readonly property var error: isError ? session.error : null
    property var operationError: null
    property int lastExitCode: 0
    property double _nowMs: Date.now()
    readonly property double elapsedMs: startedAtMs > 0 && !selecting && isActive ? Math.max(0, _nowMs
                                                                                             - startedAtMs) :
                                                                                    0
    signal commandFinished(string command, bool ok)
    signal commandError(string code, string message)
    signal selectionCancelled

    function report(problem) {
        const code = problem.code || "invalid_key_response";
        const message = problem.message || (code === "recording_watch_unavailable" ? qsTr(
                                                                                         "Could not monitor the recording") :
                                                                                     qsTr("Recording command failed"));
        root.operationError = {
            code,
            message
        };
        root.commandError(code, message);
    }
    function available() {
        if (client)
            return true;
        report({
                   code: "recording_client_missing",
                   message: qsTr("Restart Clavis with the updated recording service")
               });
        return false;
    }
    function stop() {
        return available() && !isStopPending && (isRecording || state === "paused") && client.stop();
    }
    onCommandError: (code, message) => Quickshell.execDetached(["notify-send", "-a", "Clavis Shell", "-u", "critical",
                                                                "--", qsTr("Recording failed"), message])
    Connections {
        target: root.client
        function onCompleted(command, ok, exitCode) {
            root.lastExitCode = exitCode;
            if (ok)
                root.operationError = null;
            root.commandFinished(command, ok);
        }
        function onSaved(path) {
            NotificationManager.fileSaved(root.savedTitle, path);
        }
        function onCancelled() {
            root.selectionCancelled();
        }
        function onFailed(problem) {
            root.report(problem);
        }
    }
    Timer {
        interval: root.audio ? 50 : 250
        repeat: true
        running: root.isRecording || (root.audio && root.isActive)
        triggeredOnStart: true
        onTriggered: root._nowMs = Date.now()
    }
}

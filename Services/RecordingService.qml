pragma Singleton
import QtQuick

RecordingSession {
    id: root
    audio: false
    property string requestedType: "video"
    readonly property string recordingType: isSelecting || isStarting ? requestedType : session.type
                                                                        || requestedType

    readonly property bool isSelecting: selecting
    savedTitle: recordingType === "gif" ? qsTr("GIF saved") : qsTr("Screen recording saved")

    function start(type, options) {
        if (root.isActive || root.isStopPending || !root.available())
            return false;
        const settings = options || {};
        root.requestedType = type === "gif" ? "gif" : "video";
        root.selecting = RegionSelectionService.begin("record", {
                                                          type: root.requestedType,
                                                          audio: settings.audio || "none",
                                                          fps: settings.fps || 60,
                                                          output: settings.output || ""
                                                      });
        return root.selecting;
    }

    Connections {
        target: RegionSelectionService
        function onSelectionAccepted(action, geometry, options) {
            if (action !== "record" || !root.selecting)
                return;
            const args = ["--type", options.type, "--target", "region", "--geometry", geometry, "--audio",
                          options.audio, "--fps", String(options.fps)];
            if (options.output)
                args.push("--output", options.output);
            const accepted = geometry && root.client.start(args);
            root.selecting = false;
            if (!accepted)
                root.report({
                                code: "record_start_unavailable",
                                message: qsTr("Could not start the recording command")
                            });
        }
        function onSelectionCancelled(action) {
            if (action !== "record" || !root.selecting)
                return;
            root.selecting = false;
            root.selectionCancelled();
            root.commandFinished("record.start", false);
        }
    }
}

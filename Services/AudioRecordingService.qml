pragma Singleton
import QtQuick

RecordingSession {
    id: root
    audio: true
    property string requestedSource: "mic"
    readonly property var source: session.source || ({})
    readonly property string sourceType: isStarting ? requestedSource : source.type || requestedSource
    readonly property string sourceName: source.name || ""
    readonly property string sourceNodeName: source.nodeName || ""
    readonly property string sourceDescription: source.description || ""
    readonly property bool captureSink: source.captureSink === true
    savedTitle: sourceType === "system" ? qsTr("System audio recording saved") : qsTr(
                                              "Microphone recording saved")

    function start(source, options) {
        if (root.isActive || root.isStopPending || !root.available())
            return false;
        root.requestedSource = source === "system" ? "system" : "mic";
        const args = ["--source", root.requestedSource];
        if (options && options.output)
            args.push("--output", options.output);
        return root.client.start(args);
    }
}

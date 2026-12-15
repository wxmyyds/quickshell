pragma Singleton

import QtQuick
import Quickshell
import Clavis.Files

Singleton {
    id: root

    // A live shell can reload QML before its native singleton has been replaced.
    readonly property var backend: DesktopFiles
    readonly property bool supported: !!backend && typeof backend.requestFileAction === "function"
                                      && typeof backend.fileActionFinished === "function"
    readonly property var pending: ({})
    signal finished(string action, string path, var response)

    function run(action, path) {
        if ((action !== "open" && action !== "reveal") || typeof path !== "string" || !path.startsWith("/"))
            return;
        request(action, path, response => root.finished(action, path, response));
    }

    function request(action, path, callback) {
        if (!supported) {
            Qt.callLater(callback, {
                             schemaVersion: 1,
                             command: "file." + action,
                             path,
                             ok: false,
                             error: {
                                 code: "file_capability_missing",
                                 message: qsTranslate("FileSearchService",
                                                      "Restart Clavis with the updated file service")
                             }
                         });
            return;
        }
        const id = backend.requestFileAction(action, path);
        pending[id] = callback;
    }

    Connections {
        target: root.supported ? root.backend : null
        function onFileActionFinished(requestId, response) {
            const callback = root.pending[requestId];
            if (callback) {
                delete root.pending[requestId];
                callback(response);
            }
        }
    }
}

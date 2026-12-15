pragma Singleton

import QtQuick
import Quickshell
import Clavis.Files

Singleton {
    id: root

    property bool active: false
    property string query: ""
    property var entries: []
    property string state: "idle"
    property var error: null
    property bool limited: false
    property bool actionRunning: false
    property bool capabilityKnown: false
    property bool available: false
    property string capabilityError: "fd_unavailable"
    property int generation: 0
    property int searchGeneration: -1
    readonly property var backend: DesktopFiles
    readonly property bool supported: !!backend && typeof backend.fileStatus === "function"
                                      && typeof backend.searchFiles === "function"
                                      && typeof backend.cancelFileSearch === "function"
                                      && typeof backend.fileSearchFinished === "function"
                                      && FileActionService.supported
    signal activated

    function failure(code) {
        const messages = {
            fd_unavailable: qsTr("Install fd to search files"),
            file_capability_missing: qsTr("Restart Clavis with the updated file service"),
            invalid_file_response: qsTr("The file service returned invalid data"),
            file_missing: qsTr("The file or link target no longer exists"),
            directory_missing: qsTr("The containing folder no longer exists"),
            file_execution_blocked: qsTr("Use Apps to launch this item, or show it in the file manager"),
            dependency_missing: qsTr("The system file opener is unavailable"),
            file_action_timeout: qsTr("The system did not confirm the request in time"),
            file_search_failed: qsTr("File search failed"),
            file_action_failed: qsTr("Unable to open or show this item")
        };
        return {
            code: code,
            message: messages[code] || qsTr("File operation failed")
        };
    }

    function refresh() {
        generation += 1;
        debounce.stop();
        if (supported)
            backend.cancelFileSearch();
        entries = [];
        limited = false;
        error = null;
        if (!active) {
            state = "idle";
            return;
        }
        if (!capabilityKnown) {
            capabilityKnown = true;
            available = supported && backend.fileStatus().canSearch === true;
            capabilityError = supported ? "fd_unavailable" : "file_capability_missing";
        }
        if (!available) {
            state = "unavailable";
            error = failure(capabilityError);
            return;
        }
        state = query.trim() === "" ? "idle" : "loading";
        if (state === "loading")
            debounce.restart();
    }

    function startSearch() {
        if (!active || !available || query.trim() === "")
            return;
        searchGeneration = generation;
        backend.searchFiles(query, generation);
    }

    function execute(path, reveal) {
        if (!active || actionRunning || searchGeneration !== generation || state === "loading" || !entries.some(
                    e => e.path === path))
            return false;
        actionRunning = true;
        const actionGeneration = generation;
        error = null;
        FileActionService.request(reveal ? "reveal" : "open", path, response => {
            root.actionRunning = false;
            if (!root.active || actionGeneration !== root.generation)
                return;
            if (response.ok)
                root.activated();
            else
                root.error = root.failure(response.error.code);
        });
        return true;
    }

    onActiveChanged: {
        if (active)
            capabilityKnown = false;
        refresh();
    }
    onQueryChanged: refresh()
    Component.onDestruction: {
        if (supported && backend)
            backend.cancelFileSearch();
    }

    Timer {
        id: debounce
        interval: 180
        onTriggered: root.startSearch()
    }
    Connections {
        target: root.supported ? root.backend : null
        function onFileSearchFinished(generation, result) {
            if (!root.active || generation !== root.generation)
                return;
            if (result.error || !result.entries || typeof result.limited !== "boolean") {
                root.state = "error";
                root.error = root.failure(result.error || "invalid_file_response");
                return;
            }
            root.entries = result.entries;
            root.limited = result.limited;
            root.state = root.limited ? "limited" : root.entries.length ? "results" : "empty";
        }
    }
}

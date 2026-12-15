pragma Singleton

import QtQuick
import Quickshell
import qs.Common

Singleton {
    id: root

    readonly property string stateDir: Paths.stateHome
    readonly property string filePath: stateDir + "/todo.json"

    readonly property bool ready: todoFile.writable
    property var list: []

    function save() {
        if (!root.ready)
            return;
        todoFile.setText(JSON.stringify(root.list, null, 2));
    }

    function addTask(description) {
        const content = String(description || "").trim();
        if (!root.ready || content.length === 0)
            return false;

        root.list = [...root.list,
                     {
                         "content": content,
                         "done": false
                     }
                ];
        root.save();
        return true;
    }

    function setDone(index, done) {
        if (!root.ready || index < 0 || index >= root.list.length)
            return;

        const updated = root.list.slice();
        updated[index] = {
            "content": updated[index].content,
            "done": done
        };
        root.list = updated;
        root.save();
    }

    function markDone(index) {
        root.setDone(index, true);
    }

    function markUnfinished(index) {
        root.setDone(index, false);
    }

    function deleteItem(index) {
        if (!root.ready || index < 0 || index >= root.list.length)
            return;

        const updated = root.list.slice();
        updated.splice(index, 1);
        root.list = updated;
        root.save();
    }

    JsonStore {
        id: todoFile
        directoryStatus: StoreDirectories.stateStatus
        filePath: root.filePath
        arrayRoot: true
        onDocumentLoaded: document => {
            const items = [];
            for (const item of document) {
                if (!item || typeof item.content !== "string") {
                    reject("Invalid task list");
                    return;
                }
                items.push({
                               content: item.content,
                               done: item.done === true
                           });
            }
            root.list = items;
        }
    }
}

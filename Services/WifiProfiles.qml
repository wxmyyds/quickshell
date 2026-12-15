pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A device's nmSettings only includes profiles attached to its current scan.
// Query saved profiles independently, without secrets, and join by UUID.
Singleton {
    id: root

    property var records: []
    property string errorMessage: ""
    property bool refreshing: false
    property bool refreshAgain: false
    property string pendingUuid: ""
    property bool deleting: false
    readonly property bool busy: pendingUuid !== ""
    signal finished(string uuid, bool removed, string error)

    function refresh() {
        if (refreshing) {
            refreshAgain = true;
            return;
        }
        refreshing = true;
        errorMessage = "";
        indexProcess.running = true;
    }

    function finishRead(message) {
        errorMessage = message;
        refreshing = false;
        if (refreshAgain) {
            refreshAgain = false;
            Qt.callLater(root.refresh);
        }
    }

    function readDetails(output) {
        const args = ["nmcli", "-t", "-e", "yes", "-m", "multiline", "-f",
                      "connection.uuid,connection.id,802-11-wireless.ssid,802-11-wireless-security.key-mgmt,ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv6.method,ipv6.addresses,ipv6.gateway,ipv6.dns,802-11-wireless.cloned-mac-address",
                      "connection", "show"];
        const start = args.length;
        for (const line of output.split("\n")) {
            const [uuid, type] = line.split(":");
            if (type === "802-11-wireless" && /^[a-f0-9-]{36}$/i.test(uuid))
                args.push("uuid", uuid);
        }
        if (args.length === start) {
            records = [];
            finishRead("");
            return;
        }
        detailsProcess.command = args;
        detailsProcess.running = true;
    }

    function parse(output) {
        const list = [];
        let fields = null;
        for (const line of output.split("\n")) {
            const colon = line.indexOf(":");
            if (colon < 0)
                continue;
            const key = line.slice(0, colon);
            const value = line.slice(colon + 1).replace(/\\([:\\])/g, "$1");
            if (key === "connection.uuid") {
                fields = {};
                list.push({
                              uuid: value,
                              type: "wifi",
                              fields: fields,
                              strength: 0,
                              deviceName: ""
                          });
            }
            if (fields)
                fields[key] = value;
        }
        for (const item of list) {
            item.ssid = item.fields["802-11-wireless.ssid"] || "";
            item.name = item.fields["connection.id"] || item.ssid;
            const keyMgmt = item.fields["802-11-wireless-security.key-mgmt"];
            item.isSecure = !!keyMgmt && keyMgmt !== "owe";
        }
        records = list;
        finishRead("");
    }

    function change(uuid, properties) {
        if (!uuid || busy || !records.some(item => item.uuid === uuid))
            return false;
        pendingUuid = uuid;
        deleting = properties === null;
        mutation.command = ["nmcli", "--wait", "25", "connection", deleting ? "delete" : "modify", "uuid",
                            uuid].concat(properties || []);
        mutation.running = true;
        return true;
    }

    function finishChange(message) {
        const uuid = pendingUuid;
        pendingUuid = "";
        if (!message) {
            if (deleting)
                records = records.filter(record => record.uuid !== uuid);
            refresh();
        }
        finished(uuid, deleting, message);
    }

    Process {
        id: indexProcess
        environment: ({
                          LC_ALL: "C"
                      })
        command: ["nmcli", "-g", "UUID,TYPE", "connection", "show"]
        stdout: StdioCollector {
            id: indexOutput
        }
        stderr: StdioCollector {
            id: indexError
        }
        property bool startedOk: false
        onStarted: startedOk = true
        onRunningChanged: if (!running && !startedOk && root.refreshing)
                              root.finishRead(qsTr("Cannot read saved networks"))
        onExited: code => {
            startedOk = false;
            if (code === 0)
                root.readDetails(indexOutput.text);
            else
                root.finishRead(indexError.text.trim() || qsTr("Cannot read saved networks"));
        }
    }
    Process {
        id: detailsProcess
        environment: ({
                          LC_ALL: "C"
                      })
        stdout: StdioCollector {
            id: detailsOutput
        }
        stderr: StdioCollector {
            id: detailsError
        }
        property bool startedOk: false
        onStarted: startedOk = true
        onRunningChanged: if (!running && !startedOk && root.refreshing)
                              root.finishRead(qsTr("Cannot read saved networks"))
        onExited: code => {
            startedOk = false;
            if (code === 0)
                root.parse(detailsOutput.text);
            else
                root.finishRead(detailsError.text.trim() || qsTr("Cannot read saved networks"));
        }
    }
    Process {
        id: mutation
        stderr: StdioCollector {
            id: mutationError
        }
        property bool startedOk: false
        onStarted: startedOk = true
        onRunningChanged: if (!running && !startedOk && root.busy)
                              root.finishChange(qsTranslate("NetworkService", "Network operation failed"))
        onExited: code => {
            startedOk = false;
            root.finishChange(code === 0 ? "" : mutationError.text.trim() || qsTranslate("NetworkService",
                                                                                         "Network operation failed"));

        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    required property var target
    property string chosenUuid: ""
    property string pendingUuid: ""
    property string notice: ""
    property string failure: ""
    readonly property alias information: info
    signal removed

    readonly property var activeNetwork: {
        const active = NetworkService.activeWifi;
        if (!target || !active || active.ssid !== target.ssid || (target.deviceName && target.deviceName
                                                                  !== active.deviceName))
            return null;
        if (!target.uuid || active.profiles.some(p => p.uuid === target.uuid))
            return active;
        return null;
    }
    readonly property string activeUuid: !activeNetwork ? "" : info.details.connectionUuid || (
                                                              activeNetwork.profiles.length === 1
                                                              ? activeNetwork.profiles[0].uuid : "")
    readonly property var candidates: WifiProfiles.records.filter(record => {
        if (!target)
            return false;
        if (target.uuid)
            return target.uuid === record.uuid;
        if (target.profiles?.length)
            return target.profiles.some(p => p.uuid === record.uuid);
        return record.ssid === target.ssid;
    })
    readonly property string uuid: target?.uuid || chosenUuid || activeUuid || (candidates.length === 1
                                                                                ? candidates[0].uuid : "")
    readonly property var record: candidates.find(item => item.uuid === uuid) || null
    readonly property bool connected: !!activeNetwork && (!uuid || activeUuid === uuid)
    readonly property bool editable: !!record && !WifiProfiles.refreshing && !WifiProfiles.errorMessage &&
                                     !NetworkService.busy
    onRecordChanged: if (record)
                         advanced.load(record.fields)
    Component.onCompleted: if (record)
                               advanced.load(record.fields)

    function submit(remove) {
        failure = "";
        notice = "";
        pendingUuid = uuid;
        if (!WifiProfiles.change(uuid, remove ? null : advanced.changes)) {
            pendingUuid = "";
            failure = qsTranslate("NetworkService", "Network operation failed");
        }
    }
    Connections {
        target: WifiProfiles
        function onFinished(uuid, removed, error) {
            if (uuid !== root.pendingUuid)
                return;
            root.pendingUuid = "";
            if (error)
                root.failure = error;
            else if (removed)
                root.removed();
            else
                root.notice = root.connected ? qsTr("Saved. Reconnect to apply the changes.") : qsTranslate(
                                                   "NetworkProfileEditor", "Profile saved");
        }
    }
    banner: InlineStatusBanner {
        visible: !!message
        message: root.failure || WifiProfiles.errorMessage || NetworkService.lastError || root.notice
                 || info.connectivityException
        tone: root.failure || WifiProfiles.errorMessage || NetworkService.lastError ? "error" : root.notice ? "info" :
                                                                                                              "warning"
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Metrics.spacingS
        WifiActionButton {
            text: qsTr("Disconnect")
            enabled: root.connected && !NetworkService.busy
            onClicked: NetworkService.disconnectNetwork(root.activeNetwork)
        }
        WifiActionButton {
            text: qsTr("Forget network")
            enabled: root.editable
            onClicked: confirmForget.open()
        }
        WifiActionButton {
            text: qsTr("Share network")
            enabled: false
        }
    }
    SettingsListGroup {
        visible: root.candidates.length > 1 || !root.connected
        SettingsChoice {
            visible: root.candidates.length > 1
            title: qsTranslate("NetworkProfileEditor", "Profile name")
            value: root.uuid
            options: root.candidates.map(item => ({
                label: item.name,
                value: item.uuid
            }))
            onAccepted: value => root.chosenUuid = value
        }
        SettingsValue {
            visible: !root.connected && root.candidates.length <= 1
            title: qsTranslate("NetworkProfileEditor", "Profile name")
            value: root.record?.name || root.target?.name || "—"
        }
        SettingsValue {
            visible: !root.connected
            title: qsTranslate("NetworkProfileEditor", "SSID")
            value: root.target?.ssid || "—"
        }
    }
    NetworkConnectionInfo {
        id: info
        activeNetwork: root.activeNetwork
        visible: root.connected
    }
    WifiAdvancedGroup {
        id: advanced
        visible: !!root.record
        enabled: root.editable
        onDirtyChanged: if (dirty)
                            root.notice = ""
    }
    ActionButton {
        Layout.alignment: Qt.AlignRight
        text: qsTranslate("NetworkProfileEditor", "Apply")
        filled: true
        visible: advanced.dirty && !!root.record
        enabled: root.editable && advanced.valid
        onClicked: root.submit(false)
    }
    MaterialDialog {
        id: confirmForget
        width: Math.min(360, root.width - Metrics.spacingXL)
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        dialogTitle: qsTr("Forget network")
        messageText: qsTranslate("NetworkContent", "This will delete the saved connection for “%1”.").arg(
                         root.record?.name || "")
        actionsComponent: RowLayout {
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTranslate("NetworkPage", "Cancel")
                onClicked: confirmForget.close()
            }
            ActionButton {
                enabled: root.editable
                text: qsTr("Forget network")
                onClicked: {
                    confirmForget.close();
                    root.submit(true);
                }
            }
        }
    }
}

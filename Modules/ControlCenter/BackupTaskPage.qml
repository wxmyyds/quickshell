pragma ComponentBehavior: Bound

import "../../Common/functions/SystemFormat.js" as Format
import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Item {
    id: root

    readonly property bool taskActive: RcloneService.backupActive
    readonly property bool checking: RcloneService.backupState === "running" && (RcloneService.backupPhase
                                                                                 === "preparing"
                                                                                 || RcloneService.backupPhase
                                                                                 === "checking")
    readonly property bool transferring: RcloneService.backupPhase === "transferring"
    readonly property bool terminal: ["success", "cancelled", "error"].indexOf(RcloneService.backupState) >= 0

    signal backRequested
    readonly property Item searchLeaf: list.searchLeaf
    signal stopRequested
    signal restartRequested

    function countText(value) {
        const number = Number(value);
        return isFinite(number) && number >= 0 ? Math.round(number).toLocaleString(Qt.locale(), "f", 0) : "—";
    }

    function folderPositionText() {
        if (RcloneService.backupTotalCount <= 0)
            return "";

        return qsTr("Folder %1 / %2").arg(RcloneService.backupCurrentIndex).arg(
                    RcloneService.backupTotalCount);
    }

    function checkingStatusText() {
        if (RcloneService.backupChecks > 0) {
            if (RcloneService.backupTotalChecks > 0)
                return qsTr("Checked %1 / %2").arg(countText(RcloneService.backupChecks)).arg(countText(
                                                                                                  RcloneService.backupTotalChecks));

            return qsTr("%1 items checked").arg(countText(RcloneService.backupChecks));
        }
        if (RcloneService.backupListed > 0)
            return qsTr("%1 items scanned").arg(countText(RcloneService.backupListed));

        return qsTr("Reading the file list…");
    }

    function taskTitle() {
        if (RcloneService.backupState === "stopping")
            return qsTr("Stopping backup…");

        if (RcloneService.backupPhase === "preparing")
            return qsTr("Preparing backup");

        if (RcloneService.backupPhase === "checking")
            return RcloneService.backupChecks > 0 ? qsTr("Checking files…") : qsTr("Scanning files…");

        return qsTr("Backing up");
    }

    function terminalTitle() {
        switch (RcloneService.backupState) {
        case "success":
            return qsTr("Backup complete");
        case "cancelled":
            return qsTr("Backup stopped");
        case "error":
            return qsTr("Backup failed");
        default:
            return "";
        }
    }

    function terminalIcon() {
        switch (RcloneService.backupState) {
        case "success":
            return "cloud_done";
        case "cancelled":
            return "stop_circle";
        case "error":
            return "error";
        default:
            return "backup";
        }
    }
    property string retryError: ""

    function fraction(count, total) {
        return total >= 0 ? qsTr("%1 / %2").arg(countText(count)).arg(countText(total)) : countText(count);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Metrics.spacingM
        SettingsListPage {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            SettingsListGroup {
                visible: root.taskActive
                title: root.folderPositionText()
                SettingsRow {
                    Layout.fillWidth: true
                    title: root.taskTitle()
                    iconName: "cloud_upload"
                    supportingText: RcloneService.backupCurrentFolderName
                    trailing: InlineBusyIndicator {
                        busy: root.checking || RcloneService.backupState === "stopping"
                    }
                }
                SettingsRow {
                    Layout.fillWidth: true
                    visible: root.checking
                    title: root.checkingStatusText()
                }
                SettingsRow {
                    Layout.fillWidth: true
                    visible: root.transferring && RcloneService.backupTotalBytes > 0
                    title: qsTr("%1%").arg(Math.round(100 * RcloneService.backupProgress))
                    supportingText: qsTr("%1 / %2").arg(Format.bytes(RcloneService.backupBytes)).arg(
                                        Format.bytes(RcloneService.backupTotalBytes))
                    trailing: ThinReadOnlySlider {
                        Layout.preferredWidth: root.width * 0.4
                        value: RcloneService.backupProgress
                        Accessible.name: qsTr("Backup progress")
                    }
                }
                SettingsValue {
                    visible: root.transferring
                    title: qsTr("Transfer speed")
                    value: Format.bytesPerSecond(RcloneService.backupSpeed)
                }
                SettingsValue {
                    visible: root.transferring
                    title: qsTr("Time remaining")
                    value: RcloneService.backupEtaSeconds >= 0 ? qsTr("About %1").arg(Format.duration(
                                                                                          RcloneService.backupEtaSeconds)) :
                                                                 qsTr("Calculating")
                }
                SettingsValue {
                    visible: root.transferring
                    title: qsTr("Transferred")
                    value: root.fraction(RcloneService.backupTransfers, RcloneService.backupTotalTransfers)
                }
                SettingsValue {
                    visible: root.transferring
                    title: qsTr("Checked")
                    value: root.fraction(RcloneService.backupChecks, RcloneService.backupTotalChecks)
                }
            }
            InlineStatusBanner {
                Layout.fillWidth: true
                visible: root.taskActive && RcloneService.backupErrors > 0
                tone: "error"
                message: qsTr("Errors %1").arg(root.countText(RcloneService.backupErrors))
            }
            SettingsListGroup {
                title: qsTr("Current transfers")
                visible: root.taskActive && root.transferring
                SettingsRow {
                    visible: !RcloneService.backupTransferring.length
                    Layout.fillWidth: true
                    title: qsTr("Waiting for the next transfer…")
                }
                Repeater {
                    model: RcloneService.backupTransferring
                    delegate: SettingsRow {
                        id: transferRow
                        required property var modelData
                        required property int index
                        segmentIndex: index
                        segmentCount: RcloneService.backupTransferring.length
                        Layout.fillWidth: true
                        title: modelData.name
                        supportingText: modelData.percentage >= 0 ? qsTr("%1%").arg(Math.round(
                                                                                        modelData.percentage)) :
                                                                    ""
                        trailing: ThinReadOnlySlider {
                            visible: transferRow.modelData.percentage >= 0
                            value: transferRow.modelData.percentage / 100
                            Layout.preferredWidth: root.width * 0.35
                            Accessible.name: transferRow.title
                        }
                    }
                }
            }
            SettingsListGroup {
                visible: root.terminal
                SettingsRow {
                    Layout.fillWidth: true
                    iconName: root.terminalIcon()
                    title: root.terminalTitle()
                    supportingText: RcloneService.backupState === "success" ? qsTr(
                                                                                  "%1 · %2 files synchronized").arg(
                                                                                  Format.bytes(
                                                                                      RcloneService.backupCompletedBytes)).arg(
                                                                                  root.countText(
                                                                                      RcloneService.backupCompletedTransfers)) :
                                                                              RcloneService.backupState
                                                                              === "cancelled" ? qsTr(
                                                                                                    "Files already synchronized to the remote will be retained.") :
                                                                                                ""
                }
                SettingsValue {
                    visible: RcloneService.backupElapsedSeconds > 0
                    title: qsTr("Elapsed time")
                    value: Format.duration(RcloneService.backupElapsedSeconds)
                }
            }
            InlineStatusBanner {
                Layout.fillWidth: true
                visible: RcloneService.backupState === "error"
                tone: "error"
                message: RcloneService.backupErrorMessage || RcloneService.backupMessage
            }
            InlineStatusBanner {
                Layout.fillWidth: true
                visible: root.retryError !== ""
                tone: "error"
                message: root.retryError
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                visible: root.taskActive
                text: RcloneService.backupState === "stopping" ? qsTr("Stopping") : qsTr("Stop backup")
                iconName: "stop_circle"
                enabled: RcloneService.backupState === "running"
                onClicked: root.stopRequested()
            }
            ActionButton {
                visible: root.terminal
                text: qsTr("Back")
                onClicked: root.backRequested()
            }
            ActionButton {
                visible: RcloneService.backupState === "cancelled" || RcloneService.backupState === "error"
                text: RcloneService.backupState === "error" ? qsTr("Retry") : qsTr("Start again")
                iconName: "refresh"
                filled: true
                onClicked: root.restartRequested()
            }
        }
    }
}

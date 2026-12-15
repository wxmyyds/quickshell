pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

FloatingWindow {
    id: root

    property var parentModal: null
    property var pendingDeleteRemote: null
    property string transientMessage: ""
    property string transientTone: "info"

    function showWindow() {
        if (!root.parentModal)
            return;
        root.transientMessage = "";
        root.visible = true;
    }

    function dismiss() {
        deleteDialog.close();
        root.pendingDeleteRemote = null;
        root.visible = false;
    }

    function requestDelete(remote) {
        if (!remote || RcloneService.backupActive || RcloneService.configBusy)
            return;
        root.pendingDeleteRemote = remote;
        deleteDialog.open();
    }

    function confirmDelete() {
        if (!root.pendingDeleteRemote)
            return;
        const name = root.pendingDeleteRemote.name;
        deleteDialog.close();
        if (!RcloneService.deleteRemote(name)) {
            root.transientTone = "error";
            root.transientMessage = qsTr("Could not start deleting the cloud storage configuration");
            messageTimer.restart();
        }
    }

    visible: false
    parentWindow: root.parentModal
    // Stable compositor rule identity; visible headings remain localized.
    title: "clavis-control-center-cloud-manager"
    implicitWidth: 620
    implicitHeight: 580
    minimumSize: Qt.size(500, 440)
    color: "transparent"
    onClosed: root.visible = false

    Connections {
        target: RcloneService

        function onRemoteDeleted(remoteName) {
            root.pendingDeleteRemote = null;
            root.transientTone = "info";
            root.transientMessage = qsTr("Cloud storage “%1” was removed").arg(remoteName);
            messageTimer.restart();
        }

        function onRemoteDeleteFailed(message) {
            root.transientTone = "error";
            root.transientMessage = message;
            messageTimer.restart();
        }
    }

    Timer {
        id: messageTimer

        interval: 3200
        onTriggered: root.transientMessage = ""
    }

    FilledCardSurface {
        id: windowBackground

        anchors.fill: parent
    }

    CompositorBlurRegion {
        targetWindow: root
        backgroundItem: windowBackground
        radius: windowBackground.radius
    }

    FocusScope {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: event => {
            root.dismiss();
            event.accepted = true;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Metrics.spacingL
            spacing: Metrics.spacingM

            WizardHeader {
                Layout.fillWidth: true
                title: qsTr("Manage cloud storage")
                onCloseRequested: root.dismiss()
            }

            SettingsListPage {
                Layout.fillWidth: true
                Layout.fillHeight: true
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: root.transientMessage !== "" || RcloneService.remotesError !== ""
                    tone: root.transientMessage ? root.transientTone : "error"
                    message: root.transientMessage || RcloneService.remotesError
                }
                SettingsListGroup {
                    SettingsRow {
                        Layout.fillWidth: true
                        visible: RcloneService.remotes.length === 0
                        iconName: "cloud_off"
                        title: qsTr("No cloud storage configured")
                    }
                    Repeater {
                        model: RcloneService.remotes
                        delegate: SettingsRow {
                            id: remoteRow
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            segmentIndex: index
                            segmentCount: RcloneService.remotes.length
                            title: modelData.name
                            supportingText: RcloneService.isReadOnly(modelData) ? qsTr("%1 (read-only)").arg(
                                                                                      RcloneService.providerDisplayName(
                                                                                          modelData.type,
                                                                                          modelData.name)) :
                                                                                  RcloneService.providerDisplayName(
                                                                                      modelData.type,
                                                                                      modelData.name)
                            highlighted: RcloneService.selectedRemoteName === modelData.name
                            leading: Component {
                                CloudProviderIcon {
                                    remoteName: remoteRow.modelData.name
                                    remoteType: remoteRow.modelData.type
                                    iconSize: Metrics.iconM
                                }
                            }

                            trailing: RowLayout {
                                spacing: Metrics.spacingXS
                                IconButton {
                                    id: setDefaultButton

                                    iconName: RcloneService.selectedRemoteName === remoteRow.modelData.name
                                              ? "check_circle" : "cloud_done"
                                    iconFill: RcloneService.selectedRemoteName === remoteRow.modelData.name
                                              ? 1 : 0
                                    tooltipText: RcloneService.selectedRemoteName
                                                 === remoteRow.modelData.name ? qsTr(
                                                                                    "Current default cloud storage") :
                                                                                qsTr("Set as default")
                                    enabled: RcloneService.selectedRemoteName !== remoteRow.modelData.name &&
                                             !RcloneService.isReadOnly(remoteRow.modelData) &&
                                             !RcloneService.configBusy
                                    onClicked: RcloneService.setDefaultRemote(remoteRow.modelData.name)
                                }

                                IconButton {
                                    id: deleteButton

                                    iconName: "delete"
                                    tooltipText: qsTr("Delete")
                                    iconColor: Appearance.colors.colError
                                    enabled: !RcloneService.backupActive && !RcloneService.configBusy
                                    onClicked: root.requestDelete(remoteRow.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    MaterialDialog {
        id: deleteDialog

        anchors.centerIn: Overlay.overlay
        width: Math.min(440, root.width - Metrics.spacingL * 2)
        dialogTitle: root.pendingDeleteRemote ? qsTr("Remove “%1”?").arg(RcloneService.providerDisplayName(
                                                                             root.pendingDeleteRemote.type,
                                                                             root.pendingDeleteRemote.name)) :
                                                qsTr("Remove cloud storage")
        messageText: root.pendingDeleteRemote ? qsTr(
                                                    "Remote “%1” will be removed from the rclone configuration. Existing cloud files will not be deleted.").arg(
                                                    root.pendingDeleteRemote.name) : ""

        actionsComponent: Component {
            RowLayout {
                spacing: Metrics.spacingS
                Item {
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: qsTr("Cancel")
                    onClicked: deleteDialog.close()
                }
                ActionButton {
                    text: qsTr("Delete")
                    enabled: !RcloneService.backupActive && !RcloneService.configBusy
                    onClicked: root.confirmDelete()
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import "../../Common/functions/SystemFormat.js" as Format

SettingsListPage {
    id: root

    property var parentModal: null
    property bool refreshRequested: false
    property bool refreshConfirmed: false
    signal navigateRequested(string pageId)
    readonly property var remoteOptions: RcloneService.remotes.map(remote => {
        return ({
                    "label": remote.name,
                    "value": remote.name,
                    "remoteName": remote.name,
                    "remoteType": remote.type,
                    "enabled": !RcloneService.isReadOnly(remote),
                    "tooltip": RcloneService.isReadOnly(remote) ? qsTranslate("AdvancedPage",
                                                                              "This cloud storage is read-only and cannot be set as default") :
                                                                  ""
                });
    })

    function closeChildWindows() {
        cloudWizard.dismiss();
        cloudManager.dismiss();
    }
    function refreshConfiguration() {
        if (RcloneService.remotesLoading)
            return;

        refreshConfirmationTimer.stop();
        root.refreshRequested = true;
        root.refreshConfirmed = false;
        RcloneService.refreshRemotes();
    }
    Component.onCompleted: {
        if (RcloneService.providers.length === 0)
            RcloneService.loadProviders();
    }

    Connections {
        function onRemotesLoadingChanged() {
            if (RcloneService.remotesLoading || !root.refreshRequested)
                return;

            root.refreshRequested = false;
            if (RcloneService.remotesError === "") {
                root.refreshConfirmed = true;
                refreshConfirmationTimer.restart();
            }
        }

        target: RcloneService
    }

    Timer {
        id: refreshConfirmationTimer

        interval: 1400
        onTriggered: root.refreshConfirmed = false
    }

    SettingsSearchAnchor {
        id: searchAnchor1
        target: searchSection1
        declaration:
            '{"id":"advanced.section.cloud-storage","route":"cloud","title":"Cloud storage","context":"AdvancedPage","icon":"tune","aliases":[]}'
    }
    SettingsListGroup {
        id: searchSection1
        SettingsRow {
            id: remoteChoice
            Layout.fillWidth: true
            title: qsTranslate("AdvancedPage", "Default cloud storage")
            enabled: root.remoteOptions.length > 0 && !RcloneService.configBusy
            trailing: SearchSelectMenuField {
                Layout.maximumWidth: remoteChoice.width * 0.53
                Accessible.name: remoteChoice.title
                options: root.remoteOptions
                value: RcloneService.selectedRemoteName
                placeholder: qsTranslate("AdvancedPage", "No cloud storage selected")
                closeOnAccept: true
                showCheckmark: false
                fieldHeight: Metrics.controlHeightXL
                itemHeight: Metrics.controlHeightXL
                leadingWidth: Metrics.iconM
                enabled: options.length > 0
                onAccepted: value => {
                    return RcloneService.setDefaultRemote(value);
                }

                leadingDelegate: Component {
                    CloudProviderIcon {
                        property var optionData: null

                        remoteName: optionData ? optionData.remoteName : ""
                        remoteType: optionData ? optionData.remoteType : ""
                        iconSize: Metrics.iconM
                    }
                }
            }
        }
        SettingsRow {
            Layout.fillWidth: true
            title: qsTranslate("AdvancedPage", "Refresh configuration")
            iconName: RcloneService.remotesError ? "sync_problem" : root.refreshConfirmed ? "check" :
                                                                                            "refresh"
            interactive: true
            enabled: !RcloneService.remotesLoading && !RcloneService.configBusy
            onClicked: root.refreshConfiguration()
            trailing: InlineBusyIndicator {
                busy: RcloneService.remotesLoading
            }
        }
        SettingsLink {
            title: qsTranslate("AdvancedPage", "Add cloud storage")
            iconName: "add"
            enabled: !RcloneService.configBusy
            onClicked: cloudWizard.showWindow()
        }
        SettingsLink {
            title: qsTranslate("AdvancedPage", "View cloud storage")
            iconName: "list"
            onClicked: cloudManager.showWindow()
        }
        SettingsValue {
            title: qsTranslate("AdvancedPage", "Storage used")
            value: {
                if (!RcloneService.quotaAvailable)
                    return RcloneService.quotaState === "error" ? "—" : RcloneService.quotaMessage || "—";
                return qsTranslate("AdvancedPage", "%1 / %2 (%3%)").arg(Format.bytes(
                                                                            RcloneService.usedBytes)).arg(
                            Format.bytes(RcloneService.totalBytes)).arg(Math.round(100
                                                                                   * RcloneService.usageRatio));
            }
        }
        SettingsRow {
            Layout.fillWidth: true
            title: qsTranslate("AdvancedPage", "Refresh cloud storage information")
            iconName: "sync"
            interactive: true
            enabled: !!RcloneService.selectedRemote && RcloneService.quotaState !== "loading"
            onClicked: RcloneService.refreshCard()
            trailing: InlineBusyIndicator {
                busy: RcloneService.quotaState === "loading"
            }
        }
        CloudDirectoryRow {
            title: qsTranslate("AdvancedPage", "File upload location")
            directory: UiPreferences.cloudUploadRoot
            onCommitted: path => UiPreferences.setCloudUploadRoot(path)
        }
        BackupLink {
            onClicked: root.navigateRequested("backup")
        }
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: message !== ""
        tone: "error"
        message: RcloneService.remotesError || (RcloneService.quotaState === "error"
                                                ? RcloneService.quotaMessage : "")
    }
    CloudRemoteWizard {
        id: cloudWizard

        parentModal: root.parentModal
    }

    CloudRemoteManagerWindow {
        id: cloudManager

        parentModal: root.parentModal
    }
}

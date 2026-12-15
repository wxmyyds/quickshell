import QtQuick
import qs.Services

SettingsLink {
    title: qsTr("Computer backup")
    iconName: "backup"
    enabled: RcloneService.backupState !== "idle" || (RcloneService.selectedRemote !== null && !RcloneService.isReadOnly(
                                                          RcloneService.selectedRemote))
    supportingText: {
        if (!enabled)
            return qsTr("No writable cloud storage configured");
        if (!RcloneService.backupActive || RcloneService.backupState === "stopping")
            return RcloneService.backupMessage;
        if (RcloneService.backupPhase === "transferring" && RcloneService.backupProgress >= 0)
            return qsTr("%1: current folder %2%").arg(RcloneService.backupCurrentFolderName).arg(Math.round(
                                                                                                     RcloneService.backupProgress
                                                                                                     * 100));
        if (RcloneService.backupPhase === "checking") {
            if (RcloneService.backupChecks > 0)
                return qsTr("Checking files…");
            return RcloneService.backupListed > 0 ? qsTr("%1 items scanned").arg(RcloneService.backupListed) :
                                                    qsTr("Scanning files…");
        }
        return RcloneService.backupMessage;
    }
}

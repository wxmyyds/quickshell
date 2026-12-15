import QtCore
import QtQuick
import qs.Common
import qs.Modules.FilePicker
import qs.Services
import qs.Widgets.common

Item {
    id: root
    property var parentModal: null
    property bool presentationActive: false
    readonly property Item searchLeaf: currentPage === "task" ? task.searchLeaf : setup.searchLeaf
    readonly property string subpageTitle: currentPage === "task" ? qsTranslate("BackupSetupPage",
                                                                                "View details") : ""
    function goBack() {
        if (currentPage !== "task")
            return false;
        returnToSetup();
        return true;
    }
    property string currentPage: "setup"
    property string startError: ""
    property string retryError: ""
    readonly property bool writable: !!RcloneService.selectedRemote && !RcloneService.isReadOnly(
                                         RcloneService.selectedRemote)

    function normalizeLocalPath(path) {
        let value = String(path || "").trim();
        if (value.startsWith("file://")) {
            try {
                value = decodeURIComponent(value.substring(7));
            } catch (error) {
                value = value.substring(7);
            }
        }
        if (!value.startsWith("/"))
            return "";

        return value === "/" ? value : value.replace(/\/+$/, "");
    }

    function systemFolderDefinitions() {
        return [
                    {
                        "kind": "desktop",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.DesktopLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Desktop"),
                        "icon": "desktop_windows"
                    },
                    {
                        "kind": "documents",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.DocumentsLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Documents"),
                        "icon": "description"
                    },
                    {
                        "kind": "downloads",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.DownloadLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Downloads"),
                        "icon": "download"
                    },
                    {
                        "kind": "music",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.MusicLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Music"),
                        "icon": "music_note"
                    },
                    {
                        "kind": "pictures",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.PicturesLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Pictures"),
                        "icon": "image"
                    },
                    {
                        "kind": "videos",
                        "path": normalizeLocalPath(StandardPaths.writableLocation(
                                                       StandardPaths.MoviesLocation)),
                        "label": qsTranslate("ComputerBackupWindow", "Videos"),
                        "icon": "movie"
                    }
                ];
    }

    function defaultBackupFolders() {
        const result = [];
        const seen = {};
        for (const folder of systemFolderDefinitions()) {
            if (folder.path === "" || seen[folder.path])
                continue;

            seen[folder.path] = true;
            result.push({
                            "path": folder.path,
                            "enabled": true,
                            "kind": folder.kind
                        });
        }
        return result;
    }

    function ensureDefaults() {
        if (!UiPreferences.preferencesReady || UiPreferences.cloudBackupFoldersVersion >= 3)
            return;

        const merged = defaultBackupFolders();
        const seen = {};
        for (const folder of merged)
            seen[folder.path] = true;
        for (const folder of UiPreferences.cloudBackupFolders || []) {
            const path = normalizeLocalPath(folder && folder.path);
            if (path === "" || seen[path])
                continue;

            seen[path] = true;
            merged.push({
                            "path": path,
                            "enabled": folder.enabled === undefined ? true : !!folder.enabled,
                            "kind": String(folder && folder.kind || "custom")
                        });
        }
        UiPreferences.setCloudBackupFolders(merged);
    }

    function folderInfo(folderEntry) {
        const normalized = normalizeLocalPath(folderEntry && folderEntry.path);
        const kind = String(folderEntry && folderEntry.kind || "");
        for (const folder of systemFolderDefinitions()) {
            if (folder.kind === kind || folder.path === normalized)
                return folder;
        }
        const parts = normalized.split("/").filter(part => {
            return part !== "";
        });
        return {
            "path": normalized,
            "label": parts.length > 0 ? parts[parts.length - 1] : normalized,
            "icon": "folder"
        };
    }

    function updateFolder(index, enabled) {
        const folders = UiPreferences.cloudBackupFolders.map(folder => {
            return ({
                        "path": folder.path,
                        "enabled": folder.enabled,
                        "kind": folder.kind
                    });
        });
        if (index < 0 || index >= folders.length || RcloneService.backupActive)
            return;

        folders[index].enabled = enabled;
        UiPreferences.setCloudBackupFolders(folders);
    }

    function removeFolder(index) {
        if (RcloneService.backupActive)
            return;

        UiPreferences.setCloudBackupFolders(UiPreferences.cloudBackupFolders.filter(function (folder,
                                                                                              folderIndex) {
            return folderIndex !== index;
        }));
    }

    function addFolder(path) {
        if (RcloneService.backupActive)
            return;

        const normalized = normalizeLocalPath(path);
        if (normalized === "")
            return;

        let kind = "custom";
        for (const folder of systemFolderDefinitions()) {
            if (folder.path === normalized) {
                kind = folder.kind;
                break;
            }
        }
        const folders = UiPreferences.cloudBackupFolders.map(folder => {
            return ({
                        "path": folder.path,
                        "enabled": folder.enabled,
                        "kind": folder.kind
                    });
        });
        for (let index = 0; index < folders.length; ++index) {
            if (folders[index].path === normalized) {
                folders[index].enabled = true;
                folders[index].kind = kind;
                UiPreferences.setCloudBackupFolders(folders);
                return;
            }
        }
        folders.push({
                         "path": normalized,
                         "enabled": true,
                         "kind": kind
                     });
        UiPreferences.setCloudBackupFolders(folders);
    }

    function selectedFolders() {
        return UiPreferences.cloudBackupFolders.filter(folder => {
            return folder.enabled;
        }).map(folder => {
            return folder.path;
        });
    }

    Component.onCompleted: {
        ensureDefaults();
        currentPage = RcloneService.backupState === "idle" ? "setup" : "task";
    }
    function closeChildWindows() {
        folderPicker.dismiss();
    }
    function chooseFolder() {
        if (!RcloneService.backupActive)
            folderPicker.openAt(folderPicker.homeDir);
    }
    function startBackup() {
        const folders = selectedFolders();
        if (folders.length === 0)
            return;

        startError = "";
        retryError = "";
        if (RcloneService.backupFolders(folders))
            currentPage = "task";
        else
            startError = qsTranslate("ComputerBackupWindow",
                                     "Could not start backup. Check your cloud storage and selected folders.");
    }

    function returnToSetup() {
        currentPage = "setup";
        if (!RcloneService.backupActive)
            clearBackupStatusTimer.restart();
    }

    function restartBackup() {
        retryError = "";
        if (RcloneService.restartBackup())
            currentPage = "task";
        else
            retryError = qsTranslate("ComputerBackupWindow",
                                     "Could not restart backup. Check your cloud storage and selected folders.");
    }

    Connections {
        function onPreferencesReadyChanged() {
            if (root.presentationActive)
                root.ensureDefaults();
        }

        target: UiPreferences
    }

    Connections {
        function onBackupStateChanged() {
            if (root.presentationActive && RcloneService.backupActive)
                root.currentPage = "task";
        }

        target: RcloneService
    }

    Timer {
        id: clearBackupStatusTimer

        interval: Appearance.animation.elementResize.duration
        onTriggered: {
            if (root.currentPage === "setup" && !RcloneService.backupActive)
                RcloneService.clearCompletedBackupStatus();
        }
    }

    PageTransitionLayer {
        anchors.fill: parent
        active: root.currentPage === "setup"
        hubPage: true
        transitionsEnabled: root.presentationActive

        BackupSetupPage {
            id: setup
            anchors.fill: parent
            folderModel: UiPreferences.cloudBackupFolders
            folderInfo: entry => {
                return root.folderInfo(entry);
            }
            taskActive: RcloneService.backupActive
            canStart: root.writable && root.selectedFolders().length > 0
            startError: root.startError
            onChooseFolderRequested: root.chooseFolder()
            onUpdateFolderRequested: (index, enabled) => {
                return root.updateFolder(index, enabled);
            }
            onRemoveFolderRequested: index => {
                return root.removeFolder(index);
            }
            onStartRequested: root.startBackup()
            onViewTaskRequested: root.currentPage = "task"
        }
    }

    PageTransitionLayer {
        anchors.fill: parent
        active: root.currentPage === "task"
        transitionsEnabled: root.presentationActive

        BackupTaskPage {
            id: task
            anchors.fill: parent
            retryError: root.retryError
            onBackRequested: root.returnToSetup()
            onStopRequested: RcloneService.stopBackup()
            onRestartRequested: root.restartBackup()
        }
    }

    FilePickerWindow {
        id: folderPicker

        parentModal: root.parentModal
        requiresParentWindow: true
        selectionMode: FilePickerWindow.Folders
        allowCurrentFolderSelection: true
        dialogTitle: qsTranslate("ComputerBackupWindow", "Add backup folder")
        description: qsTranslate("ComputerBackupWindow", "Choose a folder to include in the computer backup")
        startPath: homeDir
        nameFilters: []
        windowIconName: "create_new_folder"
        emptyStateText: qsTranslate("ComputerBackupWindow", "This folder is empty")
        selectionPrompt: qsTranslate("ComputerBackupWindow", "Choose folder")
        acceptLabel: qsTranslate("ComputerBackupWindow", "Add folder")
        formatSummary: qsTranslate("ComputerBackupWindow", "Add the current folder or a selected subfolder")
        onAccepted: function (path, isDirectory) {
            if (isDirectory)
                root.addFolder(path);
        }
    }
}

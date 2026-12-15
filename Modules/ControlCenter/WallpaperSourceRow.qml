pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Modules.FilePicker
import qs.Modules.Wallpaper
import qs.Services
import qs.Widgets.common

SettingsRow {
    id: root

    required property var parentModal
    required property string output
    property bool overview: false
    readonly property string scope: overview ? "overview" : "desktop"
    readonly property string sourcePath: overview ? WallpaperService.overviewWallpaperForScreen(output) :
                                                    WallpaperService.wallpaperForScreen(output)
    readonly property string previewPath: WallpaperPaletteSession.previewForScreen(scope, output)
                                          || sourcePath

    Layout.fillWidth: true
    title: qsTranslate("WallpaperPage", "Wallpaper")
    supportingText: {
        if (!sourcePath)
            return qsTranslate("WallpaperPage", "No wallpaper selected");
        if (WallpaperService.sourceKind(sourcePath) === "palette")
            return WallpaperService.primaryColor(sourcePath);
        return sourcePath;
    }
    enabled: !overview || !PersonalizationConfig.overviewUseDesktopWallpaper
    interactive: enabled
    onClicked: root.chooseFile()
    onOutputChanged: root.dismiss()
    onEnabledChanged: if (!enabled)
                          root.dismiss()

    function chooseFile() {
        const folder = WallpaperService.isImagePath(sourcePath) ? WallpaperService.parentFolder(sourcePath) :
                                                                  "";
        browser.openAt(folder || PersonalizationConfig.wallpaperFolder);
    }

    function chooseFolder() {
        browser.openAt(PersonalizationConfig.wallpaperFolder);
    }

    function dismiss() {
        browser?.dismiss();
        picker?.close();
    }

    leading: Item {
        WallpaperImageViewport {
            anchors.fill: parent
            sourcePath: root.previewPath
            textureWidth: 96
            textureHeight: 96
        }
        MaterialSymbol {
            anchors.centerIn: parent
            visible: !root.previewPath
            text: "wallpaper"
            iconSize: Appearance.list.leadingIconSize
            color: Appearance.colors.colOnSurfaceVariant
        }
    }

    trailing: RowLayout {
        spacing: Metrics.spacingXS
        IconButton {
            iconName: "palette"
            tooltipText: qsTranslate("WallpaperPage", "Choose color")
            onClicked: picker.showFor(root.scope, root.output)
        }
        IconButton {
            iconName: "clear"
            tooltipText: qsTranslate("WallpaperPage", "Clear wallpaper")
            enabled: root.sourcePath !== ""
            onClicked: {
                if (root.overview)
                    WallpaperService.clearOverviewWallpaper(root.output);
                else
                    WallpaperService.clearWallpaper(root.output);
            }
        }
        ActionButton {
            text: qsTr("Choose")
            containerColor: Appearance.colors.colLayer2
            contentColor: Appearance.colors.colOnSurfaceVariant
            onClicked: root.chooseFile()
        }
    }

    WallpaperFileBrowser {
        id: browser
        parentModal: root.parentModal
        startPath: PersonalizationConfig.wallpaperFolder
        selectionMode: root.overview ? FilePickerWindow.Files : FilePickerWindow.FilesAndFolders
        allowCurrentFolderSelection: !root.overview
        dialogTitle: root.overview ? qsTr("Select overview wallpaper") : qsTranslate("WallpaperFileBrowser",
                                                                                     "Select wallpaper or folder")
        description: root.overview ? qsTr("Choose an image for the overview") : qsTranslate(
                                         "WallpaperFileBrowser",
                                         "Select an image as wallpaper or a folder as the wallpaper directory")
        selectionPrompt: root.overview ? qsTr("Select a wallpaper") : qsTranslate("WallpaperFileBrowser",
                                                                                  "Select a wallpaper or folder")
        onFolderSelected: path => WallpaperService.setWallpaperFolder(path)
        onFileSelected: path => {
            if (root.overview)
                WallpaperService.setOverviewWallpaper(path, root.output);
            else
                WallpaperService.setWallpaperFromFile(path, root.output);
        }
    }

    WallpaperColorPicker {
        id: picker
        parentModal: root.parentModal
    }
}

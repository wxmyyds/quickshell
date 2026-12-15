pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Modules.FilePicker
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    property var parentModal: null
    function closeChildWindows() {
        avatarPicker.dismiss();
        bannerEditor.close();
    }
    property ProfileBannerEditor bannerEditor: ProfileBannerEditor {
        parentModal: root.parentModal
    }
    AccountProfileHeader {
        Layout.fillWidth: true
        enabled: PersonalizationConfig.ready
        wallpaperPath: root.bannerEditor.source
        previewWallpaperPath: root.bannerEditor.previewSource
        onBannerFileActivated: root.bannerEditor.chooseFile()
        onBannerColorActivated: root.bannerEditor.chooseColor()
        onBannerCleared: root.bannerEditor.clear()
    }
    SettingsListGroup {
        SettingsLink {
            title: qsTr("Choose avatar")
            supportingText: SystemIdentityService.ready ? SystemIdentityService.accountIdentity :
                                                          SystemIdentityService.errorMessage
            enabled: !AvatarService.busy
            leading: Component {
                Image {
                    source: AvatarService.avatarUrl
                    sourceSize: Qt.size(64, 64)
                    fillMode: Image.PreserveAspectCrop
                    Image {
                        anchors.fill: parent
                        visible: parent.status === Image.Error
                        source: Paths.fileUrl(Paths.defaultAvatar)
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectCrop
                    }
                }
            }
            onClicked: avatarPicker.openAt(avatarPicker.picturesDir)
        }
    }
    FilePickerWindow {
        id: avatarPicker

        parentModal: root.parentModal
        requiresParentWindow: true
        dialogTitle: qsTr("Choose avatar")
        onAccepted: (path, isDirectory) => {
            if (!isDirectory)
                AvatarService.setAvatar(path);
        }
    }
}

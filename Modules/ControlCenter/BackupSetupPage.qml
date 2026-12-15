pragma ComponentBehavior: Bound

import qs.Services
import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

Item {
    id: root

    property var folderModel: []
    property var folderInfo: function (entry) {
        return ({
                    "label": String(entry && entry.path || ""),
                    "icon": "folder"
                });
    }
    property bool taskActive: false
    property bool canStart: false

    readonly property Item searchLeaf: list.searchLeaf
    signal chooseFolderRequested
    signal updateFolderRequested(int index, bool enabled)
    signal removeFolderRequested(int index)
    signal startRequested
    signal viewTaskRequested
    property string startError: ""

    ColumnLayout {
        anchors.fill: parent
        spacing: Metrics.spacingM
        SettingsListPage {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            SettingsListGroup {
                SettingsValue {
                    title: qsTranslate("AdvancedPage", "Cloud storage")
                    value: RcloneService.selectedRemote && !RcloneService.isReadOnly(
                               RcloneService.selectedRemote) ? RcloneService.selectedRemoteName : qsTr(
                                                                   "No writable cloud storage configured")
                }
                CloudDirectoryRow {
                    title: qsTr("Computer backup location")
                    enabled: !root.taskActive
                    directory: UiPreferences.cloudBackupRoot
                    onCommitted: path => UiPreferences.setCloudBackupRoot(path)
                }
                SettingsLink {
                    visible: root.taskActive
                    title: qsTr("View details")
                    supportingText: qsTr(
                                        "A backup is in progress. Folder settings cannot be changed temporarily.")
                    iconName: "sync"
                    onClicked: root.viewTaskRequested()
                }
            }
            Text {
                Layout.fillWidth: true
                text: qsTr(
                          "Selected folders are synchronized to the cloud. Replaced or deleted files are retained in timestamped history versions.")
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Typography.bodyMedium.family
                font.pixelSize: Typography.bodyMedium.pixelSize
                wrapMode: Text.Wrap
            }
            SettingsListGroup {
                visible: true
                title: qsTr("Backup folders")
                SettingsRow {
                    Layout.fillWidth: true
                    visible: root.folderModel.length === 0
                    iconName: "folder_off"
                    title: qsTr("No backup folders added")
                }
                Repeater {
                    model: root.folderModel
                    delegate: SettingsRow {
                        id: folderRow
                        required property var modelData
                        required property int index
                        readonly property var info: root.folderInfo(modelData)
                        Layout.fillWidth: true
                        segmentIndex: index
                        segmentCount: root.folderModel.length
                        iconName: info.icon
                        title: info.label
                        supportingText: modelData.path
                        enabled: !root.taskActive
                        trailing: [
                            IconButton {
                                iconName: "close"
                                tooltipText: qsTr("Remove %1").arg(folderRow.info.label)
                                onClicked: root.removeFolderRequested(folderRow.index)
                            },
                            StyledSwitch {
                                checked: folderRow.modelData.enabled
                                Accessible.name: qsTr("Back up %1").arg(folderRow.info.label)
                                onToggled: root.updateFolderRequested(folderRow.index, checked)
                            }
                        ]
                    }
                }
            }
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: root.startError !== ""
            tone: "error"
            message: root.startError
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: qsTr("Add another path")
                iconName: "create_new_folder"
                enabled: !root.taskActive
                onClicked: root.chooseFolderRequested()
            }
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                text: qsTr("Start backup")
                iconName: "backup"
                filled: true
                enabled: root.canStart && !root.taskActive
                onClicked: root.startRequested()
            }
        }
    }
}

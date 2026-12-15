pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services
import QtQuick.Controls

Item {
    id: root
    property var pendingRemoveEntry: null
    property bool browsing: false
    readonly property string subpageTitle: browsing ? qsTr("Add application") : ""
    readonly property Item searchLeaf: browsing ? browser : list.searchLeaf
    function goBack() {
        if (!browsing)
            return false;
        browsing = false;
        return true;
    }
    function openSearchPath(path, serial) {
        goBack();
        return "ready";
    }
    function closeChildWindows() {
        removeDialog.close();
        goBack();
    }
    function requestRemove(entry) {
        root.pendingRemoveEntry = entry;
        removeDialog.open();
    }

    function removePendingEntry() {
        const entry = root.pendingRemoveEntry;
        removeDialog.close();
        root.pendingRemoveEntry = null;
        if (entry)
            AutostartService.remove(entry);
    }

    Component.onCompleted: AutostartService.initialize()
    SettingsListPage {
        id: list
        anchors.fill: parent
        hubPage: true
        active: !root.browsing
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: AutostartService.lastError !== "" && !AutostartService.initializationFailed
            tone: "error"
            message: AutostartService.lastError
        }

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: AutostartService.lastMessage !== ""
            tone: "info"
            message: AutostartService.lastMessage
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !AutostartService.initializing && AutostartService.initializationFailed
            spacing: Metrics.spacingS

            InlineStatusBanner {
                Layout.fillWidth: true
                tone: "error"
                message: AutostartService.lastError
            }

            ActionButton {
                text: qsTr("Retry")
                filled: true
                onClicked: AutostartService.initialize()
            }
        }

        SettingsListGroup {
            id: addSection
            enabled: AutostartService.ready
            SettingsSearchAnchor {
                target: addSection
                declaration:
                    '{"id":"general.autostart.section.add-application-to-autostart","route":"general.autostart","title":"Add application to autostart","context":"AutostartPage","icon":"rocket_launch","aliases":[]}'
            }
            SettingsLink {
                title: qsTr("Add application")
                iconName: "add"
                onClicked: root.browsing = true
            }
        }
        SettingsListGroup {
            id: entries
            title: qsTr("User autostart applications")
            enabled: AutostartService.ready
            SettingsSearchAnchor {
                target: entries
                declaration:
                    '{"id":"general.autostart.section.user-autostart-applications","route":"general.autostart","title":"User autostart applications","context":"AutostartPage","icon":"rocket_launch","aliases":[]}'
            }
            SettingsRow {
                Layout.fillWidth: true
                segmentIndex: 0
                segmentCount: AutostartService.entries.length + 1
                title: AutostartService.initializing ? qsTr("Initializing the user autostart directory…") :
                                                       AutostartService.listing ? qsTr(
                                                                                      "Loading user autostart entries…") :
                                                                                  qsTr("Refresh")
                iconName: "refresh"
                interactive: true
                trailing: InlineBusyIndicator {
                    busy: AutostartService.initializing || AutostartService.listing
                }
                onClicked: AutostartService.refresh()
            }
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: Appearance.list.leadingSpace
                Layout.rightMargin: Appearance.list.trailingSpace
                Layout.topMargin: Appearance.list.topPadding
                visible: AutostartService.ready && AutostartService.entries.length === 0
                text: qsTr("No autostart applications")
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Typography.bodyMedium.family
                font.pixelSize: Typography.bodyMedium.pixelSize
                wrapMode: Text.Wrap
            }
            Repeater {
                model: AutostartService.entries
                delegate: SettingsRow {
                    id: entry
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    segmentIndex: index + 1
                    segmentCount: AutostartService.entries.length + 1
                    title: modelData.valid ? modelData.name : qsTr("Invalid entry: %1").arg(modelData.name)
                    supportingText: modelData.valid ? modelData.exec : modelData.error
                    leading: ThemeIcon {
                        anchors.centerIn: parent
                        width: Metrics.iconM
                        height: width
                        iconSource: ApplicationService.iconSourceForEntry(entry.modelData)
                    }
                    trailing: [
                        IconButton {
                            iconName: "delete"
                            accessibleName: qsTr("Delete")
                            onClicked: root.requestRemove(entry.modelData)
                        },
                        StyledSwitch {
                            checked: entry.modelData.valid && !entry.modelData.hidden
                            enabled: entry.modelData.valid
                            Accessible.name: entry.title
                            onToggled: AutostartService.setEnabled(entry.modelData, checked)
                        }
                    ]
                }
            }
        }
    }
    PageTransitionLayer {
        id: browserLayer
        anchors.fill: parent
        active: root.browsing
        Loader {
            id: browser
            anchors.fill: parent
            active: browserLayer.active || browserLayer.opacity > 0
            sourceComponent: AutostartBrowser {
                onSelected: app => {
                    AutostartService.addApplication(app);
                    root.goBack();
                }
            }
        }
    }
    MaterialDialog {
        id: removeDialog

        anchors.centerIn: Overlay.overlay
        width: Math.min(420, root.width - Metrics.spacingL * 2)
        dialogTitle: qsTr("Delete autostart entry?")
        messageText: root.pendingRemoveEntry ? qsTr("The autostart entry “%1” will be deleted.").arg(
                                                   root.pendingRemoveEntry.name) : ""

        actionsComponent: Component {
            RowLayout {
                spacing: Metrics.spacingS

                Item {
                    Layout.fillWidth: true
                }

                ActionButton {
                    text: qsTr("Cancel")
                    onClicked: removeDialog.close()
                }

                ActionButton {
                    text: qsTr("Delete")
                    onClicked: root.removePendingEntry()
                }
            }
        }
    }
}

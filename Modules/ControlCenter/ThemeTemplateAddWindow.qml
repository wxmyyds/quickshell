pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common
import qs.Modules.FilePicker

FloatingWindow {
    id: root

    property var parentModal: null
    property string sourcePath: ""
    property bool advanced: false

    function showWindow() {
        root.sourcePath = "";
        idField.text = "";
        outputField.text = "";
        hookField.text = "";
        root.advanced = false;
        ThemeTemplateService.operationError = "";
        root.visible = true;
    }
    function dismiss() {
        picker.dismiss();
        root.visible = false;
    }

    visible: false
    parentWindow: root.parentModal
    // Stable compositor rule identity; visible headings remain localized.
    title: "clavis-control-center-template-add"
    implicitWidth: 580
    implicitHeight: 640
    minimumSize: Qt.size(460, 480)
    color: "transparent"
    onClosed: root.dismiss()

    Connections {
        target: ThemeTemplateService
        function onAdded(templateId) {
            if (root.visible)
                root.dismiss();
        }
    }

    FilledCardSurface {
        id: background
        anchors.fill: parent
    }
    CompositorBlurRegion {
        targetWindow: root
        backgroundItem: background
        radius: background.radius
    }
    FocusScope {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: root.dismiss()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Metrics.spacingL
            spacing: Metrics.spacingM

            WizardHeader {
                Layout.fillWidth: true
                title: qsTr("Add theme template")
                onCloseRequested: root.dismiss()
            }
            SettingsListPage {
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: !ThemeTemplateService.busy
                SettingsListGroup {
                    SettingsRow {
                        Layout.fillWidth: true
                        iconName: "description"
                        title: qsTr("Template file")
                        supportingText: root.sourcePath
                        interactive: true
                        onClicked: picker.openAt(Paths.homeDir)
                        trailing: MaterialSymbol {
                            text: "folder_open"
                            iconSize: Metrics.iconM
                            color: Appearance.colors.colOnSurfaceVariant
                        }
                    }
                }
                SettingsFormField {
                    id: idField
                    readonly property bool duplicate: text === "quickshell" || ThemeTemplateService.containsId(
                                                          text)
                    Layout.fillWidth: true
                    labelText: qsTr("Template ID")
                    error: text !== "" && (duplicate || !/^[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*$/.test(text))
                }
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: idField.error
                    tone: "error"
                    message: idField.duplicate ? qsTr("Duplicate template ID") : qsTr("Invalid template ID")
                }
                SettingsFormField {
                    id: outputField
                    Layout.fillWidth: true
                    labelText: qsTr("Output path")
                    placeholderText: "~/"
                }
                SettingsListGroup {
                    SettingsRow {
                        Layout.fillWidth: true
                        title: qsTr("Advanced options")
                        interactive: true
                        onClicked: root.advanced = !root.advanced
                        trailing: MaterialSymbol {
                            text: root.advanced ? "expand_less" : "expand_more"
                            iconSize: Metrics.iconM
                            color: Appearance.colors.colOnSurfaceVariant
                        }
                    }
                }
                CollapseArea {
                    expanded: root.advanced || hookField.text.trim() !== ""
                    Text {
                        Layout.fillWidth: true
                        text: qsTr(
                                  "This command runs every time the theme is regenerated. Only enable trusted templates.")
                        color: Appearance.colors.colOnSurfaceVariant
                        font.family: Fonts.ui
                        font.pixelSize: Typography.bodyMedium.pixelSize
                        wrapMode: Text.Wrap
                    }
                }
                CollapseArea {
                    expanded: root.advanced
                    SettingsFormField {
                        id: hookField
                        Layout.fillWidth: true
                        labelText: qsTr("Run command after generation")
                    }
                }
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: ThemeTemplateService.operationError !== ""
                    tone: "error"
                    message: ThemeTemplateService.operationError
                }
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: addActions.implicitHeight

                InlineBusyIndicator {
                    anchors.right: addActions.left
                    anchors.rightMargin: Metrics.spacingXS
                    anchors.verticalCenter: parent.verticalCenter
                    width: implicitWidth
                    height: implicitHeight
                    busy: ThemeTemplateService.adding
                }

                RowLayout {
                    id: addActions

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter

                    ActionButton {
                        text: qsTr("Cancel")
                        enabled: !ThemeTemplateService.adding
                        onClicked: root.dismiss()
                    }
                    ActionButton {
                        text: qsTr("Add")
                        filled: true
                        enabled: !ThemeTemplateService.busy && root.sourcePath !== "" && idField.text !== ""
                                 && !idField.error && outputField.text.trim() !== ""
                        onClicked: ThemeTemplateService.add(idField.text, root.sourcePath, outputField.text,
                                                            hookField.text)
                    }
                }
            }
        }
    }
    FilePickerWindow {
        id: picker
        parentModal: root
        requiresParentWindow: true
        selectionMode: FilePickerWindow.Files
        nameFilters: ["*"]
        dialogTitle: qsTr("Choose template file")
        description: ""
        windowIconName: "description"
        emptyStateText: qsTr("No files available")
        selectionPrompt: qsTr("Choose template file")
        formatSummary: ""
        onAccepted: (path, isDirectory) => {
            if (!isDirectory)
                root.sourcePath = path;
        }
    }
}

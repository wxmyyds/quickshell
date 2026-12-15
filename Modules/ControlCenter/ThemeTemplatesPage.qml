pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    property var parentModal: null
    readonly property bool templateBusy: ThemeTemplateService.busy || ThemeService.generating
    property var pendingDeleteTemplate: null

    function requestTemplateDeletion(template) {
        root.pendingDeleteTemplate = template;
        templateDialog.open();
    }

    function closeChildWindows() {
        templateAddWindow.dismiss();
        templateDialog.close();
    }
    SettingsSearchAnchor {
        id: searchAnchor2
        target: templateActions
        declaration:
            '{"id":"advanced.section.theme-template-generation","route":"templates","title":"Theme template generation","context":"AdvancedPage","icon":"tune","aliases":[]}'
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: templateActions.implicitHeight

        InlineBusyIndicator {
            anchors.right: templateActions.left
            anchors.rightMargin: Metrics.spacingXS
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            height: implicitHeight
            busy: (!ThemeTemplateService.ready && !ThemeTemplateService.error) || ThemeTemplateService.busy
                  || (ThemeService.generating && ThemeService.generationTemplateId === "")
        }

        RowLayout {
            id: templateActions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            IconButton {
                iconName: "refresh"
                tooltipText: qsTranslate("AdvancedPage", "Refresh templates")
                onClicked: ThemeTemplateService.refresh()
            }
            IconButton {
                tooltipText: qsTranslate("AdvancedPage", "Add template")
                iconName: "add"
                enabled: !root.templateBusy && PersonalizationConfig.ready
                onClicked: templateAddWindow.showWindow()
            }
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: ThemeTemplateService.error !== ""
        tone: "error"
        message: ThemeTemplateService.error
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !templateAddWindow.visible && ThemeTemplateService.operationError !== ""
        tone: "error"
        message: ThemeTemplateService.operationError
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: ThemeService.generationError !== "" || ThemeService.externalGenerationError !== ""
        tone: "error"
        message: ThemeService.generationError !== "" ? qsTranslate("AdvancedPage",
                                                                   "Failed to generate theme colors") :
                                                       qsTranslate("AdvancedPage",
                                                                   "Some theme templates failed to generate")
        StyledToolTip {
            extraVisibleCondition: errorHover.hovered
            text: ThemeService.generationError || ThemeService.externalGenerationError
        }
        HoverHandler {
            id: errorHover
        }
    }
    SettingsListGroup {
        visible: ThemeTemplateService.templates.length > 0
        Repeater {
            model: ThemeTemplateService.templates

            SettingsRow {
                id: templateRow
                required property var modelData
                required property int index
                segmentIndex: index
                segmentCount: ThemeTemplateService.templates.length

                Layout.fillWidth: true
                iconName: modelData.valid ? modelData.icon : "error"
                title: modelData.title
                supportingText: !modelData.valid ? modelData.error : modelData.origin === "user" ? qsTranslate(
                                                                                                       "AdvancedPage",
                                                                                                       "User templates") :
                                                                                                   ""

                trailing: Item {
                    implicitWidth: templateRowActions.implicitWidth
                    implicitHeight: templateRowActions.implicitHeight

                    InlineBusyIndicator {
                        anchors.right: templateRowActions.left
                        anchors.rightMargin: Metrics.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        width: implicitWidth
                        height: implicitHeight
                        busy: templateRow.modelData.valid && ThemeService.generating
                              && ThemeService.generationTemplateId === templateRow.modelData.id
                    }

                    RowLayout {
                        id: templateRowActions

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Item {
                            visible: templateRow.modelData.hasPostHook
                            implicitWidth: Metrics.controlHeightM
                            implicitHeight: Metrics.controlHeightM
                            Accessible.role: Accessible.StaticText
                            Accessible.name: qsTranslate("AdvancedPage", "Run after each generation: %1").arg(
                                                 templateRow.modelData.postHook)

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "terminal"
                                iconSize: Metrics.iconM
                                color: Appearance.colors.colOnSurfaceVariant
                            }
                            HoverHandler {
                                id: hookHover
                            }
                            StyledToolTip {
                                extraVisibleCondition: hookHover.hovered
                                text: qsTranslate("AdvancedPage", "Run after each generation:\n%1").arg(
                                          templateRow.modelData.postHook)
                            }
                        }
                        IconButton {
                            visible: templateRow.modelData.origin === "user"
                            iconName: "folder_open"
                            tooltipText: qsTranslate("AdvancedPage", "Open template location") + "\n"
                                         + templateRow.modelData.inputPath + "\n" + qsTranslate("AdvancedPage",
                                                                                                "Output: %1").arg(
                                             templateRow.modelData.outputPath)
                            onClicked: ThemeTemplateService.openLocation(templateRow.modelData)
                        }
                        IconButton {
                            visible: templateRow.modelData.origin === "user"
                            iconName: "delete"
                            tooltipText: qsTranslate("AdvancedPage", "Delete template")
                            enabled: !ThemeTemplateService.busy && !ThemeService.generating
                                     && PersonalizationConfig.ready
                            onClicked: root.requestTemplateDeletion(templateRow.modelData)
                        }
                        StyledSwitch {
                            enabled: templateRow.modelData.valid && !ThemeService.generating &&
                                     !ThemeTemplateService.busy && PersonalizationConfig.ready
                            checked: templateRow.modelData.valid
                                     && PersonalizationConfig.isThemeTemplateEnabled(templateRow.modelData.id)
                            Accessible.name: qsTranslate("AdvancedPage", "Enable the %1 theme template").arg(
                                                 templateRow.modelData.title)
                            onToggled: ThemeService.setThemeTemplateEnabled(templateRow.modelData.id, checked)
                        }
                    }
                }
            }
        }
    }

    SettingsListGroup {
        visible: ThemeTemplateService.ready && !ThemeTemplateService.templates.length &&
                 !ThemeTemplateService.error
        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("No templates available")
        }
    }
    ThemeTemplateAddWindow {
        id: templateAddWindow
        parentModal: root.parentModal
    }

    MaterialDialog {
        id: templateDialog
        anchors.centerIn: Overlay.overlay
        width: Math.min(480, root.width - 32)
        dialogTitle: root.pendingDeleteTemplate ? qsTranslate("AdvancedPage", "Delete “%1”?").arg(
                                                      root.pendingDeleteTemplate.title) : ""
        messageText: qsTranslate("AdvancedPage",
                                 "Delete the template and its registration. Keep generated output files.")
        onClosed: root.pendingDeleteTemplate = null
        actionsComponent: Component {
            RowLayout {
                Item {
                    Layout.fillWidth: true
                }
                ActionButton {
                    text: qsTranslate("AdvancedPage", "Cancel")
                    onClicked: templateDialog.close()
                }
                ActionButton {
                    text: qsTranslate("AdvancedPage", "Delete")
                    enabled: !ThemeTemplateService.busy && !ThemeService.generating
                             && PersonalizationConfig.ready
                    onClicked: {
                        if (root.pendingDeleteTemplate)
                            ThemeTemplateService.remove(root.pendingDeleteTemplate.id);
                        templateDialog.close();
                    }
                }
            }
        }
    }
}

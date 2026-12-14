import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    readonly property Item searchLeaf: masterSwitch.checked ? overviewFlickable : masterSwitch

    Component.onCompleted: NiriConfigService.refresh()

    SettingMasterSwitch {
        id: masterSwitch

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        enabled: BlurService.available
        title: qsTr("Background blur")
        checked: PersonalizationConfig.shellBlurEnabled
        onToggled: value => PersonalizationConfig.setShellBlurEnabled(value)
    }

    InlineStatusBanner {
        id: statusBanner

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: masterSwitch.bottom
        width: masterSwitch.width
        visible: message.length > 0 && (!masterSwitch.checked || !setupPrompt.visible
                                        || BlurService.versionErrorText.length > 0)
        tone: BlurService.lastError ? "error" : "warning"
        message: BlurService.lastError || (!BlurService.runningOnNiri ? qsTranslate("NiriSetupPrompt",
                                                                                    "Available in a niri session") :
                                                                        "")
    }

    StyledFlickable {
        id: overviewFlickable

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: statusBanner.visible ? statusBanner.bottom : masterSwitch.bottom
        anchors.bottom: parent.bottom
        visible: masterSwitch.visible && masterSwitch.checked
        contentWidth: width
        contentHeight: contentColumn.y + contentColumn.implicitHeight + Metrics.pageMargin

        ColumnLayout {
            id: contentColumn

            width: masterSwitch.width
            x: masterSwitch.x
            y: Metrics.spacingL
            spacing: Metrics.spacingL

            NiriSetupPrompt {
                id: setupPrompt

                Layout.fillWidth: true
                title: qsTr("Background effects")
                description: qsTr("Create or connect the Clavis X-Ray rules.")
                integrationState: NiriConfigService.state("effects")
                busy: NiriConfigService.busy && NiriConfigService.activeFeature === "effects"
                blocked: NiriConfigService.busy
                error: NiriConfigService.error
                onSetupRequested: NiriConfigService.setup("effects")
            }

            SettingsSection {
                id: searchSection0
                Layout.fillWidth: true
                flat: true
                title: searchAnchor0.title
                SettingsSearchAnchor {
                    id: searchAnchor0
                    target: masterSwitch.checked ? searchSection0 : masterSwitch
                    declaration:
                        '{"id":"general.effects.section.background","route":"general.effects","title":"Background","context":"GeneralEffectsPage","icon":"blur_on","aliases":[]}'
                }
                iconName: "wallpaper"

                GeneralSliderSetting {
                    title: qsTr("Background opacity")
                    from: 0
                    to: 100
                    stepSize: 1
                    suffix: "%"
                    value: PersonalizationConfig.shellBackgroundOpacity * 100
                    onMoved: value => PersonalizationConfig.setShellBackgroundOpacity(value / 100)
                }

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Blur wallpaper only")
                    supportingText: BlurService.niriIntegrationReady ? qsTr(
                                                                           "Turning this off also blurs windows and uses more resources") :
                                                                       qsTr("Configure Niri blur integration first")

                    trailing: StyledSwitch {
                        enabled: BlurService.available && BlurService.niriIntegrationReady
                        checked: PersonalizationConfig.shellBlurXray
                        Accessible.name: qsTr("Blur wallpaper only")
                        onToggled: PersonalizationConfig.setShellBlurXray(checked)
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    readonly property string pageTitle: qsTr("Transparency and blur")

    Component.onCompleted: BlurService.refreshIntegrationState()

    master: SettingMasterSwitch {
        id: masterSwitch
        enabled: BlurService.available
        title: qsTr("Background blur")
        checked: PersonalizationConfig.shellBlurEnabled
        onToggled: value => PersonalizationConfig.setShellBlurEnabled(value)
    }

    banner: InlineStatusBanner {
        visible: message.length > 0 && (!masterSwitch.checked || !setupPrompt.visible
                                        || BlurService.versionErrorText.length > 0)
        tone: BlurService.lastError ? "error" : "warning"
        message: BlurService.lastError || (!BlurService.runningOnNiri ? qsTranslate("NiriSetupPrompt",
                                                                                    "Available in a niri session") :
                                                                        "")
    }

    SettingsSearchAnchor {
        id: searchAnchor0
        target: masterSwitch.checked ? backgroundGroup : masterSwitch
        declaration:
            '{"id":"general.effects.section.background","route":"general.effects","title":"Background","context":"GeneralEffectsPage","icon":"blur_on","aliases":[]}'
    }

    NiriSetupPrompt {
        id: setupPrompt
        Layout.fillWidth: true
        title: qsTr("Background effects")
        description: qsTr("Create or connect the Clavis X-Ray rules.")
        integrationState: NiriConfigService.state("effects")
        busy: BlurService.integrationBusy
        blocked: NiriConfigService.busy
        error: NiriConfigService.error
        onSetupRequested: BlurService.configureNiriIntegration()
    }

    SettingsListGroup {
        id: backgroundGroup

        SettingsSlider {
            title: qsTr("Background opacity (%)")
            from: 0
            to: 100
            stepSize: 1
            value: PersonalizationConfig.shellBackgroundOpacity * 100
            onMoved: value => PersonalizationConfig.setShellBackgroundOpacity(value / 100)
        }

        SettingsToggle {
            title: qsTr("Blur wallpaper only")
            supportingText: BlurService.niriIntegrationReady ? qsTr(
                                                                   "Turning this off also blurs windows and uses more resources") :
                                                               qsTr("Configure Niri blur integration first")
            enabled: BlurService.available && BlurService.niriIntegrationReady
            checked: PersonalizationConfig.shellBlurXray
            onToggled: value => PersonalizationConfig.setShellBlurXray(value)
        }
    }
}

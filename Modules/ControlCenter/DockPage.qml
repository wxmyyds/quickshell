import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    master: SettingMasterSwitch {
        id: masterSwitch
        title: qsTr("Dock")
        checked: DockService.enabled
        onToggled: value => DockService.setOption("enabled", value)
    }

    banner: InlineStatusBanner {
        visible: message.length > 0
        tone: "error"
        message: DockService.configError
    }

    SettingsListGroup {
        id: appearanceSection
        title: appearanceAnchor.title
        SettingsSearchAnchor {
            id: appearanceAnchor

            target: masterSwitch.checked ? appearanceSection : masterSwitch
            declaration:
                '{"id":"general.dock.section.appearance","route":"general.dock","title":"Appearance","context":"DockPage","icon":"dock_to_bottom","aliases":["size","position","magnification"]}'
        }

        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("Screen edge")
            trailing: StyledButtonGroup {
                buttonHeight: 36
                model: [
                    {
                        value: "left",
                        label: qsTr("Left")
                    },
                    {
                        value: "bottom",
                        label: qsTr("Bottom")
                    },
                    {
                        value: "right",
                        label: qsTr("Right")
                    }
                ]
                currentValue: DockService.position
                onValueSelected: value => DockService.setOption("position", String(value))
            }
        }
        SettingsSlider {
            title: qsTr("Icon size")
            from: 32
            to: 80
            stepSize: 2
            value: DockService.iconSize
            onMoved: value => DockService.setOption("iconSize", value)
        }
    }

    SettingsListGroup {
        id: behaviorSection
        title: behaviorAnchor.title
        SettingsSearchAnchor {
            id: behaviorAnchor

            target: masterSwitch.checked ? behaviorSection : masterSwitch
            declaration:
                '{"id":"general.dock.section.behavior","route":"general.dock","title":"Behavior","context":"DockPage","icon":"touch_app","aliases":["auto hide","bounce","recent","indicators","pin","minimize","animation","genie","scale"]}'
        }

        SettingsToggle {
            title: qsTr("Magnify on hover")
            checked: DockService.magnification
            onToggled: value => DockService.setOption("magnification", value)
        }
        SettingsSlider {
            title: qsTr("Magnification (%)")
            enabled: DockService.magnification
            from: 100
            to: 200
            stepSize: 5
            value: DockService.magnificationScale * 100
            onMoved: value => DockService.setOption("magnificationScale", value / 100)
        }
        SettingsToggle {
            title: qsTr("Bounce when launching")
            checked: DockService.launchBounce
            onToggled: value => DockService.setOption("launchBounce", value)
        }
        SettingsToggle {
            title: qsTr("Show recent applications")
            checked: DockService.showRecent
            onToggled: value => DockService.setOption("showRecent", value)
        }
        SettingsToggle {
            title: qsTr("Show running indicators")
            checked: DockService.showIndicators
            onToggled: value => DockService.setOption("showIndicators", value)
        }
        SettingsToggle {
            title: qsTr("Pin applications from the menu")
            checked: DockService.contextPinning
            onToggled: value => DockService.setOption("contextPinning", value)
        }

        NiriSetupPrompt {
            Layout.fillWidth: true
            visible: DockService.supportsMinimizeEffects && integrationState !== "ready" && (integrationState
                                                                                             !== "loading"
                                                                                             || error.length
                                                                                             > 0)
            title: qsTr("First-time setup")
            description: qsTr("Set up window minimization animations.")
            integrationState: NiriConfigService.state("minimize-animation")
            busy: NiriConfigService.busy && NiriConfigService.activeFeature === "minimize-animation"
            blocked: NiriConfigService.busy
            error: NiriConfigService.errorFeature === "minimize-animation" ? NiriConfigService.error :
                                                                             NiriConfigService.readError
            onSetupRequested: NiriConfigService.setup("minimize-animation")
        }

        SettingsRow {
            Layout.fillWidth: true
            visible: !DockService.supportsMinimizeEffects || NiriConfigService.ready("minimize-animation")
            title: qsTr("Minimize animation")
            supportingText: !DockService.supportsMinimizeEffects ? qsTr(
                                                                       "Window animation selection is unavailable in this session") :
                                                                   NiriConfigService.minimizeAnimationsDisabled
                                                                   ? qsTr("Animations are disabled in your configuration") :
                                                                     ""
            trailing: Item {
                implicitWidth: effectButtons.implicitWidth
                implicitHeight: effectButtons.implicitHeight
                StyledButtonGroup {
                    id: effectButtons
                    buttonHeight: 36
                    anchors.fill: parent
                    enabled: DockService.supportsMinimizeEffects && NiriConfigService.ready(
                                 "minimize-animation") && !NiriConfigService.busy
                    model: [
                        {
                            value: "genie",
                            label: qsTr("Genie")
                        },
                        {
                            value: "scale",
                            label: qsTr("Scale")
                        }
                    ]
                    currentValue: NiriConfigService.minimizeEffect
                    onValueSelected: value => NiriConfigService.setMinimizeEffect(String(value))
                }
                InlineBusyIndicator {
                    anchors.right: effectButtons.left
                    anchors.rightMargin: Metrics.spacingS
                    anchors.verticalCenter: effectButtons.verticalCenter
                    busy: NiriConfigService.busy && NiriConfigService.activeFeature === "minimize-animation"
                }
            }
        }

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: NiriConfigService.ready("minimize-animation") && NiriConfigService.errorFeature
                     === "minimize-animation" && NiriConfigService.error.length > 0
            tone: "error"
            message: NiriConfigService.error
        }
        SettingsToggle {
            title: qsTr("Automatically hide")
            checked: DockService.autoHide
            onToggled: value => DockService.setOption("autoHide", value)
        }
    }

    SettingsListGroup {
        id: previewsSection
        visible: DockService.supportsThumbnails
        title: previewsAnchor.title
        SettingsSearchAnchor {
            id: previewsAnchor
            target: masterSwitch.checked && DockService.supportsThumbnails ? previewsSection : masterSwitch
            declaration:
                '{"id":"general.dock.section.previews","route":"general.dock","title":"Window previews","context":"DockPage","icon":"preview","aliases":["thumbnails","hover"],"availability":"dock-previews"}'
        }
        SettingsToggle {
            title: qsTr("Show window thumbnails")
            checked: DockService.showThumbnails
            onToggled: value => DockService.setOption("showThumbnails", value)
        }
        SettingsSlider {
            title: qsTr("Preview size")
            enabled: DockService.showThumbnails
            from: 96
            to: 240
            stepSize: 8
            value: DockService.previewSize
            onMoved: value => DockService.setOption("previewSize", value)
        }
    }
}

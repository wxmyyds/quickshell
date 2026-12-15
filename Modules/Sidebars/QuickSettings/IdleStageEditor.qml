import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

SettingsSection {
    id: stageEditor

    required property string stageName
    required property string stageTitle
    required property string stageIcon
    property bool showDimFraction: false
    property real pullExpansion: 0
    property var timeoutOptions: []
    property real dimFraction: IdleService.dimFraction
    property Item popupBounds: null

    readonly property bool stageEnabled: !!IdleService[stageName + "Enabled"]
    readonly property real stageTimeout: Number(IdleService[stageName + "Timeout"] || 0)
    readonly property bool respectInhibitors: !!IdleService[stageName + "RespectInhibitors"]
    readonly property bool stageActive: IdleService.stages.some(stage => stage.name === stageName
                                                                         && stage.active)

    signal dimFractionMoved(real value)

    contentSpacing: Appearance.rounding.seam

    SettingsRow {
        iconContainer: false
        Layout.fillWidth: true
        iconName: stageEditor.stageIcon
        title: stageEditor.stageTitle
        supportingText: stageEditor.stageActive ? qsTranslate("IdleContent", "Triggered") : ""
        trailing: StyledSwitch {
            checked: stageEditor.stageEnabled
            enabled: IdleService.policyReady
            Accessible.name: stageEditor.stageTitle
            onToggled: IdleService.configureStage(stageEditor.stageName, checked, stageEditor.stageTimeout,
                                                  stageEditor.respectInhibitors)
        }
    }

    CollapseArea {
        Layout.fillWidth: true
        expanded: stageEditor.stageEnabled
        transitionsEnabled: stageEditor.pullExpansion === 0

        SettingsRow {
            iconContainer: false
            Layout.fillWidth: true
            title: qsTranslate("IdleContent", "Wait time")
            trailing: SearchSelectMenuField {
                Layout.preferredWidth: 180
                options: stageEditor.timeoutOptions
                value: String(stageEditor.stageTimeout)
                textRole: "label"
                valueRole: "seconds"
                maxVisibleItems: 8
                popupBoundsItem: stageEditor.popupBounds || stageEditor
                closeOnAccept: true
                enabled: IdleService.policyReady
                Accessible.name: qsTranslate("IdleContent", "%1 wait time").arg(stageEditor.stageTitle)
                onAccepted: value => IdleService.configureStage(stageEditor.stageName,
                                                                stageEditor.stageEnabled, Number(value),
                                                                stageEditor.respectInhibitors)
            }
        }

        Loader {
            Layout.fillWidth: true
            active: stageEditor.showDimFraction
            visible: active
            sourceComponent: dimFractionRow
        }

        SettingsRow {
            iconContainer: false
            Layout.fillWidth: true
            iconName: "coffee"
            title: qsTranslate("IdleContent", "Skip while keeping awake")
            trailing: StyledSwitch {
                checked: stageEditor.respectInhibitors
                enabled: IdleService.policyReady
                Accessible.name: qsTranslate("IdleContent", "%1: respect keep-awake").arg(
                                     stageEditor.stageTitle)
                onToggled: IdleService.configureStage(stageEditor.stageName, stageEditor.stageEnabled,
                                                      stageEditor.stageTimeout, checked)
            }
        }
    }

    Component {
        id: dimFractionRow

        SliderRow {
            Layout.fillWidth: true
            iconName: "brightness_4"
            title: qsTranslate("IdleContent", "Dim percentage")

            QuickMaterialSlider {
                id: dimFractionSlider
                Layout.fillWidth: true
                enabled: IdleService.policyReady
                from: 0.1
                to: 0.8
                stepSize: 0.05
                stopIndicatorValues: []
                percentText: Math.round(value * 100) + "%"
                tooltipContent: Math.round(value * 100) + "%"
                Accessible.name: qsTranslate("IdleContent", "Screen dim percentage")

                Binding {
                    target: dimFractionSlider
                    property: "value"
                    value: stageEditor.dimFraction
                    when: !dimFractionSlider.pressed
                }

                onMoved: stageEditor.dimFractionMoved(value)
            }
        }
    }
}

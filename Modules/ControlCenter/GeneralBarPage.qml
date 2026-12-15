import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    readonly property bool horizontalBar: PersonalizationConfig.barPosition === "top"
                                          || PersonalizationConfig.barPosition === "bottom"
    property string currentSection: "overview"
    readonly property string subpageTitle: root.currentSection === "components" ? qsTr("Bar components") : ""
    readonly property Item searchLeaf: currentSection === "components" ? editor.searchLeaf :
                                                                         overview.searchLeaf

    function goBack() {
        if (root.currentSection === "overview")
            return false;
        root.showOverview();
        return true;
    }

    function openSection(section) {
        root.currentSection = masterSwitch.checked && section === "components" ? "components" : "overview";
    }

    function showOverview() {
        root.currentSection = "overview";
    }

    function closeChildWindows() {
        root.showOverview();
    }

    function openSearchPath(path, serial) {
        root.openSection(path.length ? path[0] : "overview");
        return "ready";
    }

    SettingsListPage {
        id: overview
        anchors.fill: parent
        hubPage: true
        active: root.currentSection === "overview"
        master: SettingMasterSwitch {
            id: masterSwitch
            title: qsTr("Bar")
            checked: PersonalizationConfig.barEnabled
            onToggled: value => PersonalizationConfig.setValue("barEnabled", value)
            onCheckedChanged: if (!checked)
                                  root.showOverview()
        }

        SettingsListGroup {
            id: searchSection0
            title: searchAnchor0.title
            SettingsSearchAnchor {
                id: searchAnchor0
                target: masterSwitch.checked ? searchSection0 : masterSwitch
                declaration:
                    '{"id":"general.bar.section.position","route":"general.bar","title":"Position","context":"GeneralBarPage","icon":"dock_to_bottom","aliases":[]}'
            }

            SettingsToggle {
                title: qsTr("Floating")
                checked: PersonalizationConfig.barOverlay
                onToggled: value => PersonalizationConfig.setValue("barOverlay", value)
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Screen edge")
                trailing: StyledButtonGroup {
                    buttonHeight: 36
                    model: PersonalizationConfig.edgePositions
                    iconRole: ""
                    currentValue: PersonalizationConfig.barPosition
                    onValueSelected: value => PersonalizationConfig.setBarPosition(value)
                }
            }
        }

        SettingsListGroup {
            id: dimensionsSection
            title: dimensionsSearchAnchor.title
            SettingsSearchAnchor {
                id: dimensionsSearchAnchor
                target: masterSwitch.checked ? dimensionsSection : masterSwitch
                declaration:
                    '{"id":"general.bar.section.size-spacing","route":"general.bar","title":"Size and spacing","context":"GeneralBarPage","icon":"space_bar","aliases":[]}'
            }
            SettingsSlider {
                title: qsTr("Size")
                value: PersonalizationConfig.barThickness
                from: PersonalizationConfig.barDimensionLimits.thickness[1]
                to: PersonalizationConfig.barDimensionLimits.thickness[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "thickness", value)
            }
            SettingsSlider {
                title: qsTr("Edge spacing")
                value: PersonalizationConfig.barEdgeSpacing
                from: PersonalizationConfig.barDimensionLimits.edgeSpacing[1]
                to: PersonalizationConfig.barDimensionLimits.edgeSpacing[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "edgeSpacing", value)
            }
            SettingsSlider {
                title: qsTr("Exclusive zone offset")
                enabled: !PersonalizationConfig.barOverlay
                value: PersonalizationConfig.barExclusiveZoneOffset
                from: PersonalizationConfig.barDimensionLimits.exclusiveZoneOffset[1]
                to: PersonalizationConfig.barDimensionLimits.exclusiveZoneOffset[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "exclusiveZoneOffset", value)
            }
            SettingsSlider {
                title: qsTr("Inner padding")
                value: PersonalizationConfig.barInnerPadding
                from: PersonalizationConfig.barDimensionLimits.innerPadding[1]
                to: PersonalizationConfig.barDimensionLimits.innerPadding[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "innerPadding", value)
            }
            SettingsSlider {
                title: qsTr("Inset padding")
                value: PersonalizationConfig.barInsetPadding
                from: PersonalizationConfig.barDimensionLimits.insetPadding[1]
                to: PersonalizationConfig.barDimensionLimits.insetPadding[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "insetPadding", value)
            }
            SettingsSlider {
                title: qsTr("Bar length padding")
                supportingText: qsTr("Limited by the space required by visible modules.")
                value: PersonalizationConfig.barLengthPadding
                from: PersonalizationConfig.barDimensionLimits.lengthPadding[1]
                to: PersonalizationConfig.barDimensionLimits.lengthPadding[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "lengthPadding", value)
            }
            SettingsSlider {
                title: qsTr("Module corner radius")
                value: PersonalizationConfig.barModuleRadius
                from: PersonalizationConfig.barDimensionLimits.moduleRadius[1]
                to: PersonalizationConfig.barDimensionLimits.moduleRadius[2]
                stepSize: 1
                onMoved: value => PersonalizationConfig.setPanelDimension("bar", "moduleRadius", value)
            }
        }

        SettingsListGroup {
            id: searchSection1
            title: searchAnchor1.title
            SettingsSearchAnchor {
                id: searchAnchor1
                target: masterSwitch.checked ? searchSection1 : masterSwitch
                declaration:
                    '{"id":"general.bar.section.components","route":"general.bar","title":"Components","context":"GeneralBarPage","icon":"dock_to_bottom","aliases":[]}'
            }
            SettingsToggle {
                title: qsTr("Show device names")
                checked: PersonalizationConfig.barShowNames
                onToggled: value => PersonalizationConfig.setBarShowNames(value)
            }
            SettingsToggle {
                title: qsTr("Show numeric values")
                checked: PersonalizationConfig.barShowValues
                onToggled: value => PersonalizationConfig.setBarShowValues(value)
            }
        }
        SettingsListGroup {
            title: qsTr("Bar components")
            SettingsLink {
                iconName: "view_week"
                title: qsTr("Bar components")
                onClicked: root.openSection("components")
            }
        }
    }

    SettingsListPage {
        id: editor
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        active: root.currentSection === "components" && masterSwitch.checked
        scrollView.interactive: !leadingZone.dragging && !trailingZone.dragging && !quickSettingsZone.dragging
        SettingsListGroup {
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Metrics.spacingS
                spacing: Metrics.spacingL
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Drag components to reorder them or move them to the other side.")
                    color: Appearance.colors.colOnSurfaceVariant
                    font.family: Fonts.ui
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: width >= 720 ? 2 : 1
                    rowSpacing: Metrics.spacingL
                    columnSpacing: Metrics.spacingL

                    BarComponentZone {
                        id: leadingZone

                        title: root.horizontalBar ? qsTr("Left") : qsTr("Top")
                        zone: "leading"
                        otherZone: trailingZone
                        values: PersonalizationConfig.barLeadingComponents
                        options: PersonalizationConfig.barComponentOptions
                        onAdded: componentId => PersonalizationConfig.toggleBarComponent(componentId, zone)
                        onRemoved: componentId => PersonalizationConfig.removeBarComponent(componentId)
                        onMoved: (componentId, targetZone, index) => PersonalizationConfig.moveBarComponent(
                                                                         componentId, targetZone, index)
                    }

                    BarComponentZone {
                        id: trailingZone

                        title: root.horizontalBar ? qsTr("Right") : qsTr("Bottom")
                        zone: "trailing"
                        otherZone: leadingZone
                        values: PersonalizationConfig.barTrailingComponents
                        options: PersonalizationConfig.barComponentOptions
                        onAdded: componentId => PersonalizationConfig.toggleBarComponent(componentId, zone)
                        onRemoved: componentId => PersonalizationConfig.removeBarComponent(componentId)
                        onMoved: (componentId, targetZone, index) => PersonalizationConfig.moveBarComponent(
                                                                         componentId, targetZone, index)
                    }
                }

                BarComponentZone {
                    id: quickSettingsZone

                    title: qsTr("Quick settings widgets")
                    zone: "quickSettings"
                    values: PersonalizationConfig.quickSettingsComponents
                    options: PersonalizationConfig.quickSettingsComponentOptions
                    onAdded: componentId => PersonalizationConfig.toggleQuickSettingsComponent(componentId)
                    onRemoved: componentId => PersonalizationConfig.removeQuickSettingsComponent(componentId)
                    onMoved: (componentId, targetZone, index)
                             => PersonalizationConfig.moveQuickSettingsComponent(componentId, index)
                }
            }
        }
    }
}

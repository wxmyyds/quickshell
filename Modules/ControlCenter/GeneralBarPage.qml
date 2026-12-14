import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Components
import qs.Widgets.common

Item {
    id: root

    readonly property bool horizontalBar: PersonalizationConfig.barPosition === "top"
                                          || PersonalizationConfig.barPosition === "bottom"
    property string currentSection: "overview"
    property bool externalHeader: false
    readonly property string subpageTitle: root.currentSection === "components" ? qsTr("Bar components") : ""
    readonly property Item searchLeaf: currentSection === "components" ? editor : masterSwitch.checked
                                                                         ? overviewFlickable : masterSwitch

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

    SettingMasterSwitch {
        id: masterSwitch

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        visible: root.currentSection === "overview"
        onCheckedChanged: {
            if (!checked)
                root.showOverview();
        }
        title: qsTr("Show bar")
        checked: PersonalizationConfig.barEnabled
        onToggled: value => PersonalizationConfig.setValue("barEnabled", value)
    }

    StyledFlickable {
        id: overviewFlickable

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: masterSwitch.bottom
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

            SettingsSection {
                id: searchSection0
                Layout.fillWidth: true
                flat: true
                title: searchAnchor0.title
                SettingsSearchAnchor {
                    id: searchAnchor0
                    target: masterSwitch.checked ? searchSection0 : masterSwitch
                    declaration:
                        '{"id":"general.bar.section.position","route":"general.bar","title":"Position","context":"GeneralBarPage","icon":"dock_to_bottom","aliases":[]}'
                }
                iconName: "dock_to_bottom"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Floating")
                    trailing: StyledSwitch {
                        checked: PersonalizationConfig.barOverlay
                        Accessible.name: qsTr("Floating")
                        onToggled: PersonalizationConfig.setValue("barOverlay", checked)
                    }
                }

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Screen edge")

                    trailing: EdgePositionSelector {
                        position: PersonalizationConfig.barPosition
                        onPositionSelected: position => {
                            return PersonalizationConfig.setBarPosition(position);
                        }
                    }
                }
            }

            SettingsSection {
                id: dimensionsSection
                Layout.fillWidth: true
                flat: true
                title: dimensionsSearchAnchor.title
                iconName: "space_bar"
                SettingsSearchAnchor {
                    id: dimensionsSearchAnchor
                    target: masterSwitch.checked ? dimensionsSection : masterSwitch
                    declaration:
                        '{"id":"general.bar.section.size-spacing","route":"general.bar","title":"Size and spacing","context":"GeneralBarPage","icon":"space_bar","aliases":[]}'
                }

                GeneralSliderSetting {
                    title: qsTr("Edge spacing")
                    value: PersonalizationConfig.barEdgeSpacing
                    from: PersonalizationConfig.barDimensionLimits.edgeSpacing[1]
                    to: PersonalizationConfig.barDimensionLimits.edgeSpacing[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "edgeSpacing", value)
                }

                GeneralSliderSetting {
                    title: qsTr("Exclusive zone offset")
                    value: PersonalizationConfig.barExclusiveZoneOffset
                    from: PersonalizationConfig.barDimensionLimits.exclusiveZoneOffset[1]
                    to: PersonalizationConfig.barDimensionLimits.exclusiveZoneOffset[2]
                    enabled: !PersonalizationConfig.barOverlay
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "exclusiveZoneOffset",
                                                                              value)
                }

                GeneralSliderSetting {
                    title: qsTr("Size")
                    value: PersonalizationConfig.barThickness
                    from: PersonalizationConfig.barDimensionLimits.thickness[1]
                    to: PersonalizationConfig.barDimensionLimits.thickness[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "thickness", value)
                }

                GeneralSliderSetting {
                    title: qsTr("Inner padding")
                    value: PersonalizationConfig.barInnerPadding
                    from: PersonalizationConfig.barDimensionLimits.innerPadding[1]
                    to: PersonalizationConfig.barDimensionLimits.innerPadding[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "innerPadding", value)
                }

                GeneralSliderSetting {
                    title: qsTr("Inset padding")
                    value: PersonalizationConfig.barInsetPadding
                    from: PersonalizationConfig.barDimensionLimits.insetPadding[1]
                    to: PersonalizationConfig.barDimensionLimits.insetPadding[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "insetPadding", value)
                }

                GeneralSliderSetting {
                    title: qsTr("Bar length padding")
                    description: qsTr("Limited by the space required by visible modules.")
                    value: PersonalizationConfig.barLengthPadding
                    from: PersonalizationConfig.barDimensionLimits.lengthPadding[1]
                    to: PersonalizationConfig.barDimensionLimits.lengthPadding[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "lengthPadding", value)
                }

                GeneralSliderSetting {
                    title: qsTr("Module corner radius")
                    value: PersonalizationConfig.barModuleRadius
                    from: PersonalizationConfig.barDimensionLimits.moduleRadius[1]
                    to: PersonalizationConfig.barDimensionLimits.moduleRadius[2]
                    onMoved: value => PersonalizationConfig.setPanelDimension("bar", "moduleRadius", value)
                }
            }

            SettingsSection {
                id: searchSection1
                Layout.fillWidth: true
                flat: true
                title: searchAnchor1.title
                SettingsSearchAnchor {
                    id: searchAnchor1
                    target: masterSwitch.checked ? searchSection1 : masterSwitch
                    declaration:
                        '{"id":"general.bar.section.components","route":"general.bar","title":"Components","context":"GeneralBarPage","icon":"dock_to_bottom","aliases":[]}'
                }
                iconName: "view_agenda"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Show device names")
                    trailing: StyledSwitch {
                        checked: PersonalizationConfig.barShowNames
                        Accessible.name: qsTr("Show device names")
                        onToggled: PersonalizationConfig.setBarShowNames(checked)
                    }
                }
                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Show numeric values")
                    trailing: StyledSwitch {
                        checked: PersonalizationConfig.barShowValues
                        Accessible.name: qsTr("Show numeric values")
                        onToggled: PersonalizationConfig.setBarShowValues(checked)
                    }
                }

                SettingsRow {
                    Layout.fillWidth: true
                    iconName: "view_week"
                    title: qsTr("Bar components")
                    interactive: true
                    onClicked: root.openSection("components")
                    trailing: MaterialSymbol {
                        text: "chevron_right"
                        iconSize: Metrics.iconM
                        fill: 1
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }
        }
    }

    GeneralSubpageHeader {
        id: subpageHeader

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        visible: !root.externalHeader && root.currentSection === "components"
        title: root.subpageTitle
        iconName: "view_week"
        backAccessibleName: qsTr("Back to bar settings")
        onBackRequested: root.showOverview()
    }

    StyledFlickable {
        id: editor

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: subpageHeader.visible ? subpageHeader.bottom : parent.top
        anchors.bottom: parent.bottom
        visible: root.currentSection === "components" && masterSwitch.checked
        contentWidth: width
        contentHeight: editorColumn.implicitHeight + Metrics.pageMargin * 2
        interactive: !leadingZone.dragging && !trailingZone.dragging && !quickSettingsZone.dragging

        ColumnLayout {
            id: editorColumn

            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(960, Math.max(0, editor.width - Metrics.pageMargin * 2))
            y: Metrics.pageMargin
            spacing: Metrics.spacingL

            Text {
                Layout.fillWidth: true
                text: qsTr("Drag components to reorder them or move them to the other side.")
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Typography.bodyMedium.family
                font.pixelSize: Typography.bodyMedium.pixelSize
                wrapMode: Text.Wrap
            }

            GridLayout {
                Layout.fillWidth: true
                columns: width >= 840 ? 2 : 1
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
                onMoved: (componentId, targetZone, index) => PersonalizationConfig.moveQuickSettingsComponent(
                                                                 componentId, index)
            }
        }
    }
}

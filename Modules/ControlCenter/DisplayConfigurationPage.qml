import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import "../../Common/functions/DisplayConfiguration.js" as Config

SettingsListPage {
    id: root
    property var parentModal: null
    property bool advanced: false
    property bool layoutOpen: false
    property bool customScale: false
    readonly property string subpageTitle: layoutOpen ? qsTr("Identify displays") : ""
    readonly property var selected: DisplayConfigService.selected
    readonly property var settings: selected?.settings || ({})
    readonly property bool editable: !!selected && !selected.deleted && selected.editable &&
                                     !DisplayConfigService.busy
    readonly property var scales: [1, 1.25, 1.5, 1.75, 2, 2.5, 3]
    readonly property bool showCustom: customScale || !scales.includes(settings.scale || 1)
    property real savedY: 0
    onLayoutOpenChanged: {
        if (root.visible)
            pageFade.restart();
        if (layoutOpen)
            savedY = contentY;
        contentY = layoutOpen ? 0 : savedY;
    }
    ContentFade {
        id: pageFade
        target: root.scrollView
    }
    function goBack() {
        if (!layoutOpen)
            return false;
        layoutOpen = false;
        return true;
    }
    function openSearchPath(path, serial) {
        const id = ControlCenterService.searchTarget?.id;
        layoutOpen = id === "general.displays.configuration.section.layout";
        if (id === "general.displays.configuration.section.hot-corners")
            advanced = true;
        return "ready";
    }
    function edit(key, value) {
        if (editable)
            DisplayConfigService.edit(selected.key, key, value);
    }
    Component.onCompleted: DisplayConfigService.refresh()
    Connections {
        target: DisplayConfigService
        function onSelectionChanged() {
            root.customScale = false;
        }
    }
    Binding {
        target: root.scrollView
        property: "interactive"
        value: !layoutCanvas.dragging
    }
    NiriSetupPrompt {
        Layout.fillWidth: true
        title: qsTr("Display configuration")
        description: ""
        integrationState: NiriConfigService.state("outputs")
        busy: NiriConfigService.busy && NiriConfigService.activeFeature === "outputs"
        blocked: NiriConfigService.busy || DisplayConfigService.busy
        error: NiriConfigService.error
        onSetupRequested: NiriConfigService.setup("outputs")
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: DisplayConfigService.error !== ""
        tone: "error"
        message: DisplayConfigService.error
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: DisplayConfigService.validation !== ""
        message: DisplayConfigService.validation
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !!root.selected && !root.selected.editable
        message: qsTr("This output is read-only. Resolve conflicting or unsupported settings in %1.").arg(
                     root.selected?.source || "")
    }
    DisplayLayoutCanvas {
        id: layoutCanvas
        Layout.fillWidth: true
        visible: root.layoutOpen
    }
    SettingsListGroup {
        id: outputs
        title: root.layoutOpen ? layoutAnchor.title : outputAnchor.title
        SettingsSearchAnchor {
            id: layoutAnchor
            target: layoutCanvas
            declaration:
                '{"id":"general.displays.configuration.section.layout","route":"general.displays.configuration","title":"Layout","context":"DisplayConfigurationPage","icon":"monitor","aliases":[]}'
        }
        SettingsSearchAnchor {
            id: outputAnchor
            target: outputs
            declaration:
                '{"id":"general.displays.configuration.section.output-settings","route":"general.displays.configuration","title":"Output settings","context":"DisplayConfigurationPage","icon":"monitor","aliases":[]}'
        }
        SettingsChoice {
            title: qsTr("Display")
            value: DisplayConfigService.selection
            options: DisplayConfigService.draft.filter(r => !r.deleted).map(r => ({
                value: r.key,
                label: r.connected ? r.label : qsTr("%1 (disconnected)").arg(r.label)
            }))
            placeholder: qsTr("No displays")
            enabled: options.length > 0
            onAccepted: value => DisplayConfigService.selection = value
        }
        SettingsRow {
            Layout.fillWidth: true
            visible: root.layoutOpen
            title: qsTr("Identify displays")
            iconName: "id_card"
            interactive: true
            onClicked: DisplayConfigService.identifyDisplays()
        }
        Repeater {
            model: root.layoutOpen && root.selected ? ["x", "y"] : []
            SettingsRow {
                id: axis
                required property string modelData
                Layout.fillWidth: true
                enabled: root.editable
                title: modelData === "x" ? qsTr("Logical X") : qsTr("Logical Y")
                trailing: SettingsInlineField {
                    Layout.preferredWidth: 140
                    Accessible.name: axis.title
                    text: String(root.settings.position?.[axis.modelData] ?? 0)
                    validator: IntValidator {
                        locale: "C"
                    }
                    onEditingFinished: if (acceptableInput && isFinite(Number(text)))
                                           root.edit("position", Object.assign({
                                                                                   x: 0,
                                                                                   y: 0
                                                                               }, root.settings.position, {
                                                                                   [axis.modelData]: Number(
                                                                                                         text)
                                                                               }))
                }
            }
        }
        SettingsToggle {
            visible: !root.layoutOpen && !!root.selected
            title: qsTr("Enabled")
            checked: root.settings.enabled !== false
            enabled: root.editable && (!root.selected.connected || !checked
                                       || DisplayConfigService.draft.filter(r => r.connected
                                                                                 && r.settings.enabled
                                                                                 !== false).length > 1)
            onToggled: value => root.edit("enabled", value)
        }
        SettingsChoice {
            enabled: root.editable
            visible: !root.layoutOpen && !!root.selected?.connected
            title: qsTr("Resolution and refresh rate")
            value: root.settings.mode || ""
            placeholder: root.settings.mode || ""
            options: root.selected && root.selected.live ? root.selected.live.modes.map(m => ({
                value: Config.modeString(m),
                label: qsTr("%1 × %2 · %3 Hz").arg(m.width).arg(m.height).arg((m.refreshMilliHz / 1000).toFixed(
                                                                                  3))
            })) : []
            onAccepted: value => root.edit("mode", value)
        }

        SettingsChoice {
            visible: !root.layoutOpen && !!root.selected
            enabled: root.editable
            title: qsTr("Scale")
            value: root.showCustom ? "custom" : String(root.settings.scale || 1)
            options: root.scales.map(v => ({
                value: String(v),
                label: Math.round(v * 100) + "%"
            })).concat([
            {
                value: "custom",
                label: qsTr("Custom")
            }
            ])
            onAccepted: value => {
                root.customScale = value === "custom";
                if (!root.customScale)
                    root.edit("scale", Number(value));
            }
        }
        CollapseArea {
            expanded: !root.layoutOpen && !!root.selected && root.showCustom
            DisplayNumberSlider {
                enabled: root.editable
                title: qsTr("Scale (%)")
                from: 10
                to: 1000
                precision: 4
                stepSize: 0.0001
                value: (root.settings.scale || 1) * 100
                onMoved: value => root.edit("scale", value / 100)
            }
        }
        SettingsChoice {
            enabled: root.editable
            visible: !root.layoutOpen && !!root.selected
            title: qsTr("Rotation and reflection")
            options: [
                {
                    value: "normal",
                    label: qsTr("Normal")
                },
                {
                    value: "90",
                    label: "90°"
                },
                {
                    value: "180",
                    label: "180°"
                },
                {
                    value: "270",
                    label: "270°"
                },
                {
                    value: "flipped",
                    label: qsTr("Flipped")
                },
                {
                    value: "flipped-90",
                    label: qsTr("Flipped · 90°")
                },
                {
                    value: "flipped-180",
                    label: qsTr("Flipped · 180°")
                },
                {
                    value: "flipped-270",
                    label: qsTr("Flipped · 270°")
                }
            ]
            value: root.settings.transform || "normal"
            onAccepted: value => root.edit("transform", value)
        }
        SettingsChoice {
            visible: !root.layoutOpen && !!root.selected
            title: qsTr("Variable refresh rate")
            enabled: root.editable && (!root.selected.connected || root.selected.live.vrrSupported)

            options: [
                {
                    value: "off",
                    label: qsTr("Off")
                },
                {
                    value: "on",
                    label: qsTr("On")
                },
                {
                    value: "on-demand",
                    label: qsTr("On-Demand")
                }
            ]
            value: root.settings.vrr || "off"
            onAccepted: value => root.edit("vrr", value)
        }

        SettingsLink {
            visible: !root.layoutOpen
            title: layoutAnchor.title
            iconName: "screenshot_monitor"
            onClicked: {
                root.layoutOpen = true;
                DisplayConfigService.identifyDisplays();
            }
        }
        SettingsToggle {
            visible: !root.layoutOpen
            title: qsTr("Advanced settings")
            checked: root.advanced
            onToggled: value => root.advanced = value
        }
    }
    CollapseArea {
        expanded: root.advanced && !root.layoutOpen
        spacing: Metrics.spacingL
        transitionsEnabled: !root.layoutOpen
        DisplayAdvancedSettings {
            visible: !!root.selected
            enabled: root.editable
            row: root.selected
        }
        DisplayHotCornerSettings {
            id: hotCorners
            Layout.fillWidth: true
            SettingsSearchAnchor {
                target: hotCorners
                declaration:
                    '{"id":"general.displays.configuration.section.hot-corners","route":"general.displays.configuration","title":"Hot corners","context":"HotCornersPage","icon":"open_in_full","aliases":["corner actions", "screen corners"]}'
            }
        }
    }
    ActionButton {
        visible: !root.layoutOpen && !!root.selected && !root.selected.connected
        enabled: root.editable
        text: qsTr("Delete saved display")
        onClicked: {
            DisplayConfigService.forget(root.selected.key);
            DisplayConfigService.selection = DisplayConfigService.draft.find(r => !r.deleted)?.key || "";
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Metrics.spacingS
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: Metrics.iconM + Metrics.spacingXS
        }
        ActionButton {
            text: qsTr("Discard")
            enabled: DisplayConfigService.dirty && !DisplayConfigService.busy
            onClicked: {
                root.customScale = false;
                DisplayConfigService.reload();
            }
            InlineBusyIndicator {
                anchors.right: parent.left
                anchors.rightMargin: Metrics.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                busy: DisplayConfigService.busy
            }
        }
        ActionButton {
            text: qsTr("Apply")
            filled: true
            enabled: DisplayConfigService.dirty && !DisplayConfigService.busy &&
                     !DisplayConfigService.validation && NiriConfigService.ready("outputs")
            onClicked: DisplayConfigService.apply()
        }
    }
}

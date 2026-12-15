pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListGroup {
    id: root

    required property string stageName
    required property string stageTitle
    required property string stageIcon
    readonly property var stage: IdleService.stages.find(entry => entry.name === root.stageName)
    readonly property real timeout: stage?.timeout ?? 0
    property bool editingTimeout: false

    enabled: IdleService.policyReady && !!stage
    onEnabledChanged: if (!enabled)
                          editingTimeout = false
    onTimeoutChanged: editingTimeout = false

    function applyTimeout(seconds) {
        if (!enabled || !stage.enabled || !Number.isInteger(seconds) || seconds < 0 || seconds > 86400)
            return;
        editingTimeout = false;
        if (seconds !== timeout)
            IdleService.configureStage(stageName, stage.enabled, seconds, stage.respectInhibitors);
    }

    function timeoutLabel(seconds) {
        if (seconds === 0)
            return qsTranslate("SettingsCategoryPage", "Off");
        if (seconds % 60 === 0)
            return qsTranslate("IdleContent", "%n minute(s)", "", seconds / 60);
        if (Number.isInteger(seconds))
            return qsTranslate("IdleContent", "%n second(s)", "", seconds);
        return qsTr("%1 s").arg(String(seconds));
    }

    SettingsToggle {
        id: stageSwitch
        title: root.stageTitle
        iconName: root.stageIcon
        checked: root.stage?.enabled ?? false
        supportingText: root.stage?.active ? qsTranslate("IdleContent", "Triggered") : ""
        onCheckedChanged: if (!checked)
                              root.editingTimeout = false
        onToggled: value => IdleService.configureStage(root.stageName, value, root.timeout,
                                                       root.stage.respectInhibitors)
    }

    CollapseArea {
        expanded: stageSwitch.checked

        Loader {
            Layout.fillWidth: true
            sourceComponent: root.editingTimeout ? customTimeout : timeoutChoice
            Component {
                id: timeoutChoice
                SettingsChoice {
                    title: qsTranslate("IdleContent", "Wait time")
                    value: String(root.timeout)
                    options: {
                        const seconds = [0, 60, 120, 300, 600, 900, 1800, 3600, 7200];
                        if (!seconds.includes(root.timeout)) {
                            seconds.push(root.timeout);
                            seconds.sort((a, b) => a - b);
                        }
                        return seconds.map(s => ({
                            value: String(s),
                            label: root.timeoutLabel(s)
                        })).concat([
                        {
                        value: "custom",
                        label: qsTranslate("DisplayConfigurationPage", "Custom")
                    }
                        ]);
                    }
                        onAccepted: value => {
                        if (value !== "custom") {
                        root.applyTimeout(Number(value));
                        return;
                    }
                        closeMenu();
                        root.editingTimeout = true;
                    }
                    }
                    }
                        Component {
                        id: customTimeout
                        SettingsFormField {
                        id: timeoutField
                        readonly property bool valid: /^[0-9]+$/.test(text) && Number(text) <= 86400
                        Component.onCompleted: {
                        text = String(root.timeout);
                        forceActiveFocus();
                        selectAll();
                    }
                        labelText: qsTr("Wait time (seconds)")
                        Accessible.name: qsTranslate("IdleContent", "%1 wait time").arg(root.stageTitle)
                        inputMethodHints: Qt.ImhDigitsOnly
                        supportingText: qsTranslate("SecuritySettingsPage", "Set to 0 to disable the timer.")
                        errorText: valid ? "" : qsTr("Enter a whole number from 0 to 86400.")
                        onAccepted: if (valid)
                        root.applyTimeout(Number(text))
                        Keys.onEscapePressed: root.editingTimeout = false
                        trailingContentWidth: 2 * Metrics.touchTarget
                        trailingContent: RowLayout {
                        spacing: 0
                        IconButton {
                        controlSize: Metrics.touchTarget
                        iconName: "close"
                        accessibleName: qsTranslate("DisplayConfigurationPage", "Cancel")
                        onClicked: root.editingTimeout = false
                    }
                        IconButton {
                        controlSize: Metrics.touchTarget
                        iconName: "check"
                        accessibleName: qsTranslate("DisplayConfigurationPage", "Apply")
                        enabled: timeoutField.valid
                        onClicked: root.applyTimeout(Number(timeoutField.text))
                    }
                    }
                    }
                    }
                    }
                        Loader {
                        Layout.fillWidth: true
                        active: root.stageName === "dim"
                        visible: active
                        sourceComponent: SettingsSlider {
                        iconName: "brightness_4"
                        title: qsTr("Dimmed brightness (% of current)")
                        enabled: root.timeout > 0
                        from: 5
                        to: 100
                        stepSize: 1
                        value: IdleService.dimFraction * 100
                        precision: Math.abs(value - Math.round(value)) < 0.0001 ? 0 : 2
                        onCommitted: value => {
                        if (enabled && Number.isFinite(value) && value >= from && value <= to)
                        IdleService.setDimFraction(value / 100);
                    }
                    }
                    }
                        SettingsToggle {
                        iconName: "coffee"
                        title: qsTranslate("IdleContent", "Skip while keeping awake")
                        enabled: root.timeout > 0
                        checked: root.stage?.respectInhibitors ?? false
                        onToggled: value => IdleService.configureStage(root.stageName, root.stage.enabled,
                        root.timeout, value)
                    }
                    }
                    }

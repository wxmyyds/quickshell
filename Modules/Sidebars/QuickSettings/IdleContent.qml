import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

WidgetPanel {
    id: panelRoot

    property bool foreground: false
    property real pendingDimFraction: IdleService.dimFraction
    readonly property var timeoutPresetSeconds: [60, 120, 300, 600, 900, 1800, 3600, 7200]

    title: qsTr("Idle management")
    icon: "schedule"
    showBackButton: true
    backAction: () => WidgetState.quickSettingsView = "settings"

    function formatTimeout(seconds) {
        const value = Math.max(0, Number(seconds || 0));
        if (value < 60)
            return qsTr("%n second(s)", "", Math.round(value));
        const minutes = value / 60;
        return Math.abs(minutes - Math.round(minutes)) < 0.001 ? qsTr("%n minute(s)", "", Math.round(minutes)) :
                                                                 qsTr("%1 minutes").arg(minutes.toFixed(1));
    }

    function timeoutOptions(currentSeconds) {
        const values = timeoutPresetSeconds.slice();
        const current = Math.max(0, Number(currentSeconds || 0));
        if (current > 0 && values.indexOf(current) === -1)
            values.push(current);
        values.sort((a, b) => a - b);
        return values.map(value => ({
            "seconds": value,
            "label": panelRoot.formatTimeout(value)
        }));
    }

        Timer {
        id: dimFractionCommitTimer
        interval: 250
        repeat: false
        onTriggered: IdleService.setDimFraction(panelRoot.pendingDimFraction)
    }

        SidebarFlickable {
        id: sidebarScroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: content.implicitHeight + sidebarScroll.contentTopInset

        ColumnLayout {
        id: content
        y: sidebarScroll.contentTopInset
        width: parent.width
        spacing: Metrics.spacingL

        CollapseArea {
        Layout.topMargin: sidebarScroll.gapFor(0, 1)
        expanded: IdleService.lastError.length > 0
        InlineStatusBanner {
        Layout.fillWidth: true
        tone: "error"
        message: IdleService.lastError
    }
    }

        SettingsSection {
        pullExpansion: sidebarScroll.detailExpansion
        Layout.topMargin: sidebarScroll.gapFor(1, 1)
        Layout.fillWidth: true

        SettingsRow {
        iconContainer: false
        Layout.fillWidth: true
        iconName: "coffee"
        title: qsTr("Keep awake")
        trailing: StyledSwitch {
        checked: IdleService.inhibited
        enabled: !IdleService.busy
        Accessible.name: qsTr("Keep awake")
        onToggled: IdleService.setInhibited(checked)
    }
    }

        SettingsRow {
        iconContainer: false
        Layout.fillWidth: true
        iconName: "schedule"
        title: qsTr("Automatic idle")
        trailing: StyledSwitch {
        checked: IdleService.policyEnabled
        enabled: IdleService.policyReady
        Accessible.name: qsTr("Automatic idle")
        onToggled: IdleService.setPolicyEnabled(checked)
    }
    }
    }

        IdleStageEditor {
        Layout.topMargin: sidebarScroll.gapFor(2, 1)
        Layout.fillWidth: true
        pullExpansion: sidebarScroll.detailExpansion
        stageName: "dim"
        stageTitle: qsTr("Dim screen")
        stageIcon: "brightness_4"
        showDimFraction: true
        timeoutOptions: panelRoot.timeoutOptions(stageTimeout)
        popupBounds: panelRoot
        dimFraction: panelRoot.pendingDimFraction
        onDimFractionMoved: value => {
        panelRoot.pendingDimFraction = value;
        dimFractionCommitTimer.restart();
    }
    }

        IdleStageEditor {
        Layout.topMargin: sidebarScroll.gapFor(3, 1)
        Layout.fillWidth: true
        pullExpansion: sidebarScroll.detailExpansion
        stageName: "lock"
        stageTitle: qsTr("Lock session")
        stageIcon: "lock"
        timeoutOptions: panelRoot.timeoutOptions(stageTimeout)
        popupBounds: panelRoot
    }

        IdleStageEditor {
        Layout.topMargin: sidebarScroll.gapFor(4, 1)
        Layout.fillWidth: true
        pullExpansion: sidebarScroll.detailExpansion
        stageName: "displayOff"
        stageTitle: qsTr("Turn off displays")
        stageIcon: "display_settings"
        timeoutOptions: panelRoot.timeoutOptions(stageTimeout)
        popupBounds: panelRoot
    }

        IdleStageEditor {
        Layout.topMargin: sidebarScroll.gapFor(5, 1)
        Layout.fillWidth: true
        pullExpansion: sidebarScroll.detailExpansion
        stageName: "suspend"
        stageTitle: qsTr("Suspend system")
        stageIcon: "mode_standby"
        timeoutOptions: panelRoot.timeoutOptions(stageTimeout)
        popupBounds: panelRoot
    }
    }
    }
    }

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Clavis.Runtime
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListGroup {
    id: root
    title: qsTranslate("SettingsCategoryPage", "Hotspot & tethering")
    readonly property bool editable: hotspot.available && !hotspot.active && !hotspot.busy
    function clearPassword() {
        password.clear();
        password.passwordVisible = false;
    }
    function submit() {
        if (!editable)
            return;
        hotspot.start(nameField.text, password.text);
        if (hotspot.busy)
            clearPassword();
    }
    function problem(code) {
        switch (code) {
        case "invalid-ssid":
            return qsTr("Use a network name of 1–32 UTF-8 bytes.");
        case "invalid-password":
            return qsTr("Use 8–63 printable ASCII characters.");
        case "permission-denied":
            return qsTr("Permission to share this connection was denied.");
        case "unavailable":
            return qsTr("No Wi-Fi adapter available for sharing.");
        case "network-manager-error":
            return qsTr("Could not read the network status.");
        case "stop-failed":
            return qsTr("Could not stop the hotspot.");
        case "restore-failed":
            return qsTr("Could not reconnect to the previous Wi-Fi network.");
        case "timeout":
            return qsTr("The hotspot request timed out.");
        case "activation-failed":
            return qsTr("Could not start the hotspot. Check Wi-Fi and network sharing support.");
        case "":
            return "";
        default:
            return qsTr("Hotspot unavailable: %1").arg(code);
        }
    }
    WifiHotspot {
        id: hotspot
        monitoring: root.visible && ControlCenterService.visible
        onMonitoringChanged: if (!monitoring)
                                 root.clearPassword()
    }
    SettingsToggle {
        title: qsTranslate("SettingsCategoryPage", "Hotspot")
        iconName: "wifi_tethering"
        enabled: !hotspot.busy && (hotspot.active || hotspot.available)
        checked: hotspot.active
        expandSupportingText: true
        supportingText: {
            if (hotspot.active)
                return hotspot.ssid;
            if (!hotspot.available && !hotspot.busy)
                return hotspot.error ? root.problem(hotspot.error) : qsTr(
                                           "No Wi-Fi adapter available for sharing.");
            if (NetworkService.wifiConnected)
                return qsTr("Starting a hotspot may disconnect your current Wi-Fi network.");
            return hotspot.interfaceName;
        }
        onToggled: value => value ? root.submit() : hotspot.stop()
        InlineBusyIndicator {
            anchors.right: parent.right
            anchors.rightMargin: Appearance.list.trailingSpace + Metrics.controlHeightL + Metrics.spacingM
            anchors.verticalCenter: parent.verticalCenter
            busy: hotspot.busy
        }
    }
    SettingsRow {
        visible: !hotspot.active && (hotspot.available || hotspot.busy)
        enabled: root.editable
        Layout.fillWidth: true
        title: qsTr("Hotspot name")
        trailing: SettingsInlineField {
            id: nameField
            Layout.preferredWidth: root.width * 0.48
            text: "Clavis"
            Accessible.name: qsTr("Hotspot name")
            onAccepted: password.forceActiveFocus()
        }
    }
    SettingsRow {
        visible: !hotspot.active && (hotspot.available || hotspot.busy)
        enabled: root.editable
        Layout.fillWidth: true
        title: qsTranslate("AddNetworkPage", "Password")
        supportingText: qsTr("Use 8–63 printable ASCII characters.")
        expandSupportingText: true
        trailing: SettingsInlineField {
            id: password
            Layout.preferredWidth: root.width * 0.48
            passwordToggle: true
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
            Accessible.name: qsTranslate("AddNetworkPage", "Password")
            onAccepted: root.submit()
        }
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !!hotspot.error && (hotspot.available || hotspot.active)
        tone: "error"
        message: root.problem(hotspot.error)
    }
}

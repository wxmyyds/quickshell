pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    signal navigateRequested(string pageId)
    readonly property var hotspot: HotspotService.backend
    readonly property bool editable: !hotspot.active && !hotspot.busy
    function configure(start) {
        HotspotService.startAfterSave = start;
        navigateRequested("network-internet.hotspot.settings");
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
        case "invalid-options":
            return qsTr("Check the hotspot settings.");
        case "unsupported-band":
            return qsTr("This adapter does not support the selected band.");
        case "upstream-unavailable":
            return qsTr("The selected source must be the default internet connection.");
        case "wifi-interface-required":
            return qsTr("Sharing Wi-Fi requires a separate available Wi-Fi interface.");
        case "upstream-changed":
            return qsTr("Sharing stopped because the default connection changed.");
        case "":
            return "";
        default:
            return qsTr("Hotspot unavailable: %1").arg(code);
        }
    }
    SettingMasterSwitch {
        Layout.fillWidth: true
        title: qsTr("Hotspot")
        checked: root.hotspot.active
        enabled: !root.hotspot.busy && (checked || (HotspotService.supported && root.hotspot.available))
        onToggled: value => {
            if (!value)
                root.hotspot.stop();
            else if (!HotspotService.password)
                root.configure(true);
            else
                HotspotService.start();
        }
        InlineBusyIndicator {
            anchors.centerIn: parent
            busy: root.hotspot.busy
        }
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: message.length > 0
        tone: root.hotspot.error ? "error" : "warning"
        message: {
            if (!HotspotService.supported)
                return qsTranslate("SettingsCategoryPage",
                                   "Update Clavis Shell to load these device settings.");
            if (root.hotspot.error)
                return root.problem(root.hotspot.error);
            if (!root.hotspot.available && !root.hotspot.busy && !root.hotspot.active)
                return root.problem("unavailable");
            if (HotspotService.upstream !== "wifi" && root.editable && NetworkService.wifiConnected)
                return qsTr("Starting a hotspot may disconnect your current Wi-Fi network.");
            return "";
        }
    }
    SettingsListGroup {
        SettingsLink {
            iconName: "settings"
            title: SpotlightCatalog.title("network-internet.hotspot.settings")
            stateText: root.hotspot.active ? root.hotspot.ssid : HotspotService.ssid
            enabled: !root.hotspot.busy
            onClicked: root.configure(false)
        }
        SettingsChoice {
            title: qsTr("Share connection from")
            iconName: "lan"
            enabled: root.editable
            value: HotspotService.upstream
            options: [
                {
                    value: "auto",
                    label: qsTr("System default")
                },
                {
                    value: "wired",
                    label: qsTr("Ethernet")
                },
                {
                    value: "wifi",
                    label: qsTr("Wi-Fi")
                }
            ]
            supportingText: value === "auto" ? "" : qsTr(
                                                   "Sharing stops if the default connection no longer matches.")
            expandSupportingText: true
            onAccepted: value => HotspotService.upstream = value
        }
    }
}

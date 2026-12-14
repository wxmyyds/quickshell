import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsSection {
    id: root

    required property var activeNetwork
    readonly property bool wifi: activeNetwork !== null && activeNetwork.type === "wifi"
    readonly property string connectionKey: activeNetwork ? [activeNetwork.deviceName,
                                                             activeNetwork.name].join(":") : ""
    readonly property bool runtimeMatchesActive: activeNetwork !== null
                                                 && NetworkService.runtimeDetails.interfaceName
                                                 === activeNetwork.deviceName
    readonly property string connectivityException: {
        if (!root.activeNetwork || NetworkService.activeNetwork?.deviceName !== root.activeNetwork.deviceName)
            return "";
        if (NetworkService.captivePortal)
            return qsTranslate("NetworkPage", "Sign-in required");
        if (NetworkService.limitedConnectivity)
            return qsTranslate("NetworkPage", "Limited connection");
        if (NetworkService.connected && NetworkService.connectivityKnown && !NetworkService.internetAvailable)
            return qsTranslate("NetworkPage", "No internet connection");
        return "";
    }
    property bool ownsRequest: false

    // SettingsPageHost disables the outgoing page before its fade completes.
    // Release its shared request before the incoming page starts another one.
    function releaseDetails() {
        if (root.ownsRequest) {
            root.ownsRequest = false;
            NetworkService.releaseRuntimeDetails();
        }
    }

    function refreshDetails() {
        if (!root.enabled || !root.activeNetwork?.deviceName) {
            root.releaseDetails();
            return;
        }
        root.ownsRequest = true;
        NetworkService.requestRuntimeDetails(root.activeNetwork);
    }

    visible: root.activeNetwork !== null
    title: qsTranslate("NetworkPage", "Connection information")
    contentSpacing: Appearance.list.gap
    onConnectionKeyChanged: Qt.callLater(root.refreshDetails)
    onEnabledChanged: {
        if (enabled)
            Qt.callLater(root.refreshDetails);
        else
            root.releaseDetails();
    }
    Component.onCompleted: Qt.callLater(root.refreshDetails)
    Component.onDestruction: root.releaseDetails()

    Connections {
        target: NetworkService
        enabled: root.enabled

        function onOperationSucceeded(operation) {
            if (operation === "connect" || operation === "disconnect")
                Qt.callLater(root.refreshDetails);
        }

        function onProfileWriteSucceeded(uuid) {
            Qt.callLater(root.refreshDetails);
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        radius: Appearance.rounding.normal
        visible: NetworkService.runtimeDetailsError.length > 0
        tone: "error"
        message: NetworkService.runtimeDetailsError
    }

    SettingsRow {
        Layout.fillWidth: true
        title: qsTranslate("NetworkPage", "Interface")
        supportingText: root.activeNetwork ? root.activeNetwork.deviceName : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        title: qsTranslate("NetworkPage", "IP address")
        supportingText: root.runtimeMatchesActive && NetworkService.runtimeDetails.addresses
                        ? NetworkService.runtimeDetails.addresses.join(", ") : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        title: qsTranslate("NetworkPage", "Gateway")
        supportingText: root.runtimeMatchesActive ? NetworkService.runtimeDetails.gateway || "—" : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        title: qsTranslate("NetworkPage", "DNS")
        supportingText: root.runtimeMatchesActive && NetworkService.runtimeDetails.dns
                        ? NetworkService.runtimeDetails.dns.join(", ") : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        title: qsTranslate("NetworkPage", "MAC")
        supportingText: root.activeNetwork ? root.activeNetwork.address || "—" : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: root.wifi
        title: qsTranslate("NetworkPage", "Security type")
        supportingText: root.activeNetwork ? root.activeNetwork.security || qsTranslate("NetworkPage",
                                                                                        "Unknown") : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: root.wifi
        title: qsTranslate("NetworkPage", "Frequency")
        supportingText: root.runtimeMatchesActive ? NetworkService.runtimeDetails.frequency || "—" : "—"
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: !root.wifi
        title: qsTranslate("NetworkPage", "Link speed")
        supportingText: root.activeNetwork && root.activeNetwork.linkSpeed > 0 ? qsTranslate("NetworkPage",
                                                                                             "%1 Mbps").arg(
                                                                                     root.activeNetwork.linkSpeed) :
                                                                                 "—"
    }
}

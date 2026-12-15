import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListGroup {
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

    readonly property var details: runtimeMatchesActive ? NetworkService.runtimeDetails : ({})
    visible: root.activeNetwork !== null
    title: root.wifi ? qsTr("Network information") : qsTranslate("NetworkPage", "Wired network")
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
        visible: message.length > 0
        tone: "error"
        message: NetworkService.runtimeDetailsError
    }
    SettingsValue {
        visible: root.wifi
        title: qsTr("Signal strength")
        value: root.wifi ? qsTr("%1%").arg(root.activeNetwork.strength) : "—"
    }
    SettingsValue {
        visible: root.wifi
        title: qsTranslate("NetworkPage", "Security type")
        value: root.activeNetwork?.security || qsTranslate("NetworkPage", "Unknown")
    }
    SettingsValue {
        title: qsTr("Network interface")
        value: root.activeNetwork?.deviceName || "—"
        InlineBusyIndicator {
            anchors.centerIn: parent
            busy: root.ownsRequest && NetworkService.runtimeDetailsLoading
        }
    }
    SettingsValue {
        title: qsTr("MAC address")
        value: root.activeNetwork?.address || "—"
    }
    SettingsValue {
        title: qsTr("IPv4 address")
        value: root.details.addresses?.join(", ") || "—"
    }
    SettingsValue {
        title: qsTranslate("NetworkPage", "Gateway")
        value: root.details.gateway || "—"
    }
    SettingsValue {
        title: qsTranslate("NetworkPage", "DNS")
        value: root.details.dns?.join(", ") || "—"
    }
    SettingsValue {
        visible: root.wifi
        title: qsTranslate("NetworkPage", "Frequency")
        value: root.details.frequency || "—"
    }
    SettingsValue {
        visible: !root.wifi
        title: qsTranslate("NetworkPage", "Link speed")
        value: root.activeNetwork?.linkSpeed > 0 ? qsTranslate("NetworkPage", "%1 Mbps").arg(
                                                       root.activeNetwork.linkSpeed) : "—"
    }
}

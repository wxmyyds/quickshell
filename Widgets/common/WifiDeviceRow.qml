import QtQuick
import qs.Common
import qs.Services

DeviceRow {
    id: root

    required property var network
    property string connectionWarning: ""
    readonly property bool saved: !!network?.uuid
    readonly property bool connected: {
        if (!saved)
            return !!network?.active;
        if (!network.networkConnected)
            return false;
        const details = NetworkService.runtimeDetails;
        if (details.interfaceName === network.deviceName && details.connectionUuid)
            return details.connectionUuid === network.uuid;
        // NetworkManager reports connection state per network, not per profile.
        return network.nativeNetwork?.nmSettings?.length === 1;
    }
    busy: {
        if (!network || !NetworkService.wifiConnecting)
            return false;
        if (saved && NetworkService.connectTargetUuid)
            return NetworkService.connectTargetUuid === network.uuid;
        if (saved && network.nativeNetwork?.nmSettings?.length !== 1)
            return false;
        return !NetworkService.connectTargetUuid && NetworkService.connectTargetSsid === network.ssid
                && NetworkService.connectTargetDeviceName === network.deviceName;
    }
    title: network?.ssid || network?.name || ""
    iconColor: connected ? Appearance.colors.colPrimary : Appearance.colors.colOnSurfaceVariant
    iconName: {
        const strength = network?.strength || 0;
        const locked = network?.isSecure;
        if (strength >= 80)
            return locked ? "wifi_lock" : "signal_wifi_4_bar";
        if (strength >= 60)
            return locked ? "network_wifi_locked" : "network_wifi";
        if (strength >= 40)
            return locked ? "network_wifi_3_bar_locked" : "network_wifi_3_bar";
        if (strength >= 20)
            return locked ? "network_wifi_2_bar_locked" : "network_wifi_2_bar";
        return locked ? "network_wifi_1_bar_locked" : "network_wifi_1_bar";
    }
    supportingText: {
        if (!network)
            return "";
        const details = [];
        if (connected)
            details.push(qsTranslate("NetworkWifiRow", "Connected"));
        if (network.security)
            details.push(network.security);
        if (!connected)
            details.push(saved && !network.strength ? qsTranslate("NetworkWifiRow", "Not in range") :
                                                      qsTranslate("NetworkPage", "Signal %1%").arg(
                                                          network.strength));
        if (saved && network.name && network.name !== title)
            details.push(network.name);
        if (NetworkService.wifiDevices.length > 1)
            details.push(network.deviceName);
        if (connectionWarning)
            details.push(connectionWarning);
        return details.join(" · ");
    }
}

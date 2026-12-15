pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var parentModal: null
    readonly property var activeNetwork: NetworkService.activeNetwork?.type === "wired"
                                         ? NetworkService.activeNetwork : null
    readonly property var connections: {
        const profiles = NetworkService.wiredProfiles;
        const devices = NetworkService.wiredDevices;
        const rows = profiles.map(profile => ({
            profile: profile,
            device: devices.find(device => device.deviceName === profile.deviceName)
        }));
        for (const device of devices) {
            if (!profiles.some(profile => profile.deviceName === device.deviceName))
                rows.push({
                              profile: null,
                              device: device
                          });
        }
        return rows;
    }

    property bool presentationActive: false
    readonly property string pageTitle: qsTranslate("NetworkPage", "Wired network")
    readonly property string subpageTitle: config.subpageTitle
    readonly property Item searchLeaf: config.opened ? config.searchLeaf : list.searchLeaf

    function closeChildWindows() {
        config.dismiss();
    }
    function goBack() {
        return config.goBack();
    }
    function openSearchPath(path, serial) {
        root.closeChildWindows();
        return "ready";
    }

    SettingsListPage {
        id: list
        anchors.fill: parent
        hubPage: true
        active: !config.opened
        SettingsSearchAnchor {
            target: root.connections.length ? wiredConnections : list.searchLeaf
            declaration:
                '{"id":"general.network.section.wired-connections","route":"wired","title":"Wired connections","context":"NetworkPage","icon":"settings_ethernet","aliases":[]}'
        }
        banner: InlineStatusBanner {
            visible: !NetworkService.available || NetworkService.lastError.length > 0
            tone: "error"
            message: NetworkService.lastError || qsTranslate("NetworkPage", "Network service unavailable")
        }
        NetworkConnectionInfo {
            id: connectionInformation
            activeNetwork: root.activeNetwork
            enabled: root.presentationActive
        }
        SettingsListGroup {
            id: wiredConnections
            title: root.activeNetwork ? qsTr("Connection") : ""
            SettingsRow {
                Layout.fillWidth: true
                visible: NetworkService.available && root.connections.length === 0
                iconName: "link_off"
                title: qsTr("No wired adapter detected")
            }
            Repeater {
                model: root.connections
                SettingsLink {
                    id: wiredRow

                    required property int index
                    required property var modelData
                    readonly property var profile: modelData.profile
                    readonly property var device: modelData.device
                    readonly property bool connected: {
                        if (!device?.connected)
                            return false;
                        if (!profile)
                            return true;
                        const uuid = connectionInformation.details.connectionUuid;
                        if (uuid && device.deviceName === root.activeNetwork?.deviceName)
                            return profile.uuid === uuid;
                        return device.nativeNetwork?.nmSettings?.length === 1;
                    }

                    segmentIndex: index
                    segmentCount: root.connections.length
                    iconName: profile ? "tune" : "link_off"
                    title: profile && root.connections.length === 1 ? qsTr("Connection settings") : profile?.name
                                                                      || device?.name || root.pageTitle
                    supportingText: {
                        const details = [];
                        if (root.connections.length === 1 && profile && connected)
                            details.push(qsTranslate("NetworkPage", "IPv4, DNS"));
                        else {
                            if (connected)
                                details.push(qsTranslate("NetworkWifiRow", "Connected"));
                            const name = profile?.deviceName || device?.deviceName;
                            if (name && name !== title && name !== profile?.name)
                                details.push(name);
                        }
                        if (device && !device.hasLink)
                            details.push(qsTranslate("NetworkPage", "Network cable unplugged"));
                        else if (!profile)
                            details.push(qsTranslate("NetworkPage", "No editable connection"));
                        if (connected && device.linkSpeed > 0 && root.connections.length > 1)
                            details.push(qsTranslate("NetworkPage", "%1 Mbps").arg(device.linkSpeed));
                        if (connected && device.deviceName === root.activeNetwork?.deviceName
                                && connectionInformation.connectivityException)
                            details.push(connectionInformation.connectivityException);
                        return details.join(" · ");
                    }
                    enabled: NetworkService.available && !!profile
                    onClicked: config.openProfile(profile)
                }
            }
        }
    }
    NetworkConfigWindow {
        id: config
        anchors.fill: parent
    }
}

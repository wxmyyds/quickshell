pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

StyledFlickable {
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

    function closeChildWindows() {
        configWindow.dismiss();
    }

    contentWidth: width
    contentHeight: contentColumn.implicitHeight + Metrics.pageMargin * 2

    SettingsSearchAnchor {
        target: root.connections.length > 0 ? wiredConnections : root
        declaration:
            '{"id":"general.network.section.wired-connections","route":"wired","title":"Wired connections","context":"NetworkPage","icon":"settings_ethernet","aliases":[]}'
    }

    ColumnLayout {
        id: contentColumn

        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        x: Math.max(Metrics.pageMargin, (root.width - width) / 2)
        y: Metrics.pageMargin
        spacing: Metrics.spacingL

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: !NetworkService.available || NetworkService.lastError.length > 0
            tone: "error"
            message: NetworkService.lastError || qsTranslate("NetworkPage", "Network service unavailable")
        }

        SettingsRow {
            Layout.fillWidth: true
            visible: NetworkService.available && root.connections.length === 0
            iconName: "link_off"
            title: qsTr("No wired adapter detected")
        }

        SettingsSection {
            id: wiredConnections

            Layout.fillWidth: true
            visible: root.connections.length > 0
            contentSpacing: Appearance.list.gap

            Repeater {
                model: root.connections

                SettingsRow {
                    id: wiredRow

                    required property int index
                    required property var modelData
                    readonly property var profile: modelData.profile
                    readonly property var device: modelData.device
                    readonly property bool connected: {
                        if (!device?.connected)
                            return false;
                        if (!profile || !connectionInformation.runtimeMatchesActive || device.deviceName
                                !== root.activeNetwork.deviceName)
                            return true;
                        const uuid = NetworkService.runtimeDetails.connectionUuid;
                        return !uuid || profile.uuid === uuid;
                    }

                    Layout.fillWidth: true
                    segmentIndex: index
                    segmentCount: root.connections.length
                    iconName: connected ? "link" : "link_off"
                    title: profile?.name || profile?.deviceName || device?.name || qsTranslate("NetworkPage",
                                                                                               "Wired network")
                    supportingText: {
                        const details = [];
                        const name = profile?.deviceName || device?.deviceName;
                        if (name && name !== title)
                            details.push(name);
                        if (device && !device.hasLink)
                            details.push(qsTranslate("NetworkPage", "Network cable unplugged"));
                        else if (!profile)
                            details.push(qsTranslate("NetworkPage", "No editable connection"));
                        if (connected && device.linkSpeed > 0)
                            details.push(qsTranslate("NetworkPage", "%1 Mbps").arg(device.linkSpeed));
                        if (connected && device.deviceName === root.activeNetwork?.deviceName
                                && connectionInformation.connectivityException)
                            details.push(connectionInformation.connectivityException);
                        return details.join(" · ");
                    }
                    highlighted: connected
                    interactive: profile !== null
                    onClicked: configWindow.openProfile(profile, "")

                    trailing: MaterialSymbol {
                        visible: wiredRow.interactive
                        text: "chevron_right"
                        iconSize: Metrics.iconS
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }
        }

        NetworkConnectionInfo {
            id: connectionInformation

            Layout.fillWidth: true
            activeNetwork: root.activeNetwork
        }
    }

    NetworkConfigWindow {
        id: configWindow

        parentModal: root.parentModal
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var parentModal: null
    property bool presentationActive: false
    readonly property string pageTitle: qsTr("Wi-Fi")
    readonly property string subpageTitle: config.subpageTitle
    readonly property Item searchLeaf: config.opened ? config.searchLeaf : list.searchLeaf
    readonly property bool wifiAvailable: NetworkService.available && NetworkService.wifiAvailable
                                          && NetworkService.wifiHardwareEnabled
    readonly property bool contentEnabled: root.wifiAvailable && NetworkService.wifiEnabled
    readonly property var activeNetwork: root.contentEnabled ? NetworkService.activeWifi : null
    readonly property var knownNetworks: NetworkService.nearbyWifiNetworks.filter(network => !network.active
                                                                                             && network.known)
    readonly property var nearbyNetworks: NetworkService.nearbyWifiNetworks.filter(network => !network.active
                                                                                              && !network.known)
    readonly property string unavailableReason: {
        if (!NetworkService.available)
            return qsTr("Network service unavailable");
        if (!NetworkService.wifiAvailable)
            return qsTr("No wireless adapter detected");
        if (!NetworkService.wifiHardwareEnabled)
            return qsTr("Disabled by a hardware switch or rfkill");
        return "";
    }

    function goBack() {
        return config.goBack();
    }
    function closeChildWindows() {
        config.dismiss();
    }
    function openSearchPath(path, serial) {
        if (root.activeNetwork && ControlCenterService.searchTarget?.id === connectionAnchor.entry.id) {
            if (!config.wifiDetailsOpen || !config.information?.visible || config.selectedProfile?.ssid
                    !== root.activeNetwork.ssid || config.selectedProfile?.deviceName
                    !== root.activeNetwork.deviceName) {
                config.dismiss();
                config.openProfile(root.activeNetwork);
            }
            return config.information ? "ready" : "loading";
        }
        config.dismiss();
        return "ready";
    }
    onContentEnabledChanged: if (!root.contentEnabled)
                                 root.closeChildWindows()
    onPresentationActiveChanged: {
        if (root.presentationActive)
            NetworkService.acquireScan("control-center-network");
        else
            NetworkService.releaseScan("control-center-network");
    }
    Component.onDestruction: if (root.presentationActive)
                                 NetworkService.releaseScan("control-center-network")

    Timer {
        id: initialLoadTimer
        interval: 4000
        running: root.presentationActive && root.contentEnabled
    }

    SettingsListPage {
        id: list
        anchors.fill: parent
        hubPage: true
        active: !config.opened
        master: SettingMasterSwitch {
            id: masterSwitch
            title: qsTr("Wi-Fi")
            checked: root.contentEnabled
            enabled: root.wifiAvailable && !NetworkService.busy
            onToggled: value => NetworkService.setWifiEnabled(value)
            SettingsSearchAnchor {
                target: masterSwitch
                declaration:
                    '{"id":"general.network.section.wi-fi","route":"general.network","title":"Wi-Fi","context":"NetworkPage","icon":"wifi","aliases":[]}'
            }
        }
        banner: InlineStatusBanner {
            visible: message.length > 0
            tone: NetworkService.lastError || !NetworkService.available ? "error" : "warning"
            message: [NetworkService.lastError, root.unavailableReason].filter(value => !!value).join("\n")
        }
        SettingsListGroup {
            id: available
            title: qsTr("Available networks")
            visible: !!root.activeNetwork || root.knownNetworks.length > 0
            SettingsSearchAnchor {
                id: connectionAnchor
                target: config.information || (root.activeNetwork ? available : masterSwitch)
                declaration:
                    '{"id":"general.network.section.connection-information","route":"general.network","title":"Connection information","context":"NetworkPage","icon":"wifi","aliases":[]}'
            }
            Repeater {
                model: root.activeNetwork ? [root.activeNetwork] : []
                NetworkWifiRow {
                    required property var modelData
                    network: modelData
                    segmentIndex: 0
                    segmentCount: root.knownNetworks.length + 1
                    connectionWarning: NetworkService.captivePortal ? qsTr("Sign-in required") :
                                                                      NetworkService.limitedConnectivity
                                                                      ? qsTr("Limited connection") :
                                                                        NetworkService.connectivityKnown &&
                                                                        !NetworkService.internetAvailable
                                                                        ? qsTr("No internet connection") : ""
                    onClicked: config.openProfile(modelData)
                }
            }
            Repeater {
                model: root.contentEnabled ? root.knownNetworks : []
                delegate: wifiDelegate
            }
        }
        SettingsListGroup {
            title: qsTr("Nearby networks")
            Repeater {
                model: root.contentEnabled ? root.nearbyNetworks : []
                delegate: wifiDelegate
            }
            SettingsRow {
                Layout.fillWidth: true
                visible: root.nearbyNetworks.length === 0
                iconName: initialLoadTimer.running ? "wifi_find" : "search_off"
                title: initialLoadTimer.running ? qsTr("Searching for nearby networks") : qsTr(
                                                      "No nearby networks found")
                trailing: InlineBusyIndicator {
                    busy: initialLoadTimer.running
                }
            }
        }
        SettingsListGroup {
            id: otherSettings
            SettingsSearchAnchor {
                target: root.contentEnabled ? otherSettings : masterSwitch
                declaration:
                    '{"id":"general.network.section.other-settings","route":"general.network","title":"Other settings","context":"NetworkPage","icon":"wifi","aliases":[]}'
            }
            SettingsLink {
                iconName: "bookmarks"
                title: qsTr("All saved networks")
                onClicked: config.openSavedNetworks()
            }
            SettingsLink {
                iconName: "add"
                title: qsTr("Add network")
                enabled: !NetworkService.busy
                onClicked: config.openAddNetwork()
            }
        }
    }
    Component {
        id: wifiDelegate
        NetworkWifiRow {
            required property int index
            required property var modelData
            readonly property int activeOffset: modelData.known && root.activeNetwork ? 1 : 0
            network: modelData
            enabled: !NetworkService.busy
            segmentIndex: index + activeOffset
            segmentCount: modelData.known ? root.knownNetworks.length + activeOffset :
                                            root.nearbyNetworks.length
            separateDetails: modelData.known
            onDetailsRequested: config.openProfile(modelData)
            onClicked: {
                if (modelData.active)
                    config.openProfile(modelData);
                else if (modelData.known)
                    config.connectNetwork(modelData);
                else
                    config.openNearby(modelData);
            }
        }
    }
    NetworkConfigWindow {
        id: config
        anchors.fill: parent
    }
}

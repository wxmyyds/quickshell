import QtQuick

import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

WidgetPanel {
    id: root

    property bool foreground: false
    readonly property bool isActive: root.foreground && WidgetState.quickSettingsView === "network"
    property bool scanLeaseAcquired: false
    property bool initialLoadAttempted: false
    property bool initialLoading: false
    property bool refreshLoading: false
    property var pendingForgetNetwork: null
    property var passwordTarget: null
    readonly property bool networkUsable: NetworkService.available && NetworkService.wifiAvailable
                                          && NetworkService.wifiHardwareEnabled && NetworkService.wifiEnabled
    readonly property bool canChange: root.networkUsable && !NetworkService.busy
    readonly property var savedWifiProfiles: NetworkService.savedWifiProfiles
    readonly property var availableWifiNetworks: NetworkService.nearbyWifiNetworks.filter(network =>
    !network.active && !network.known)
    readonly property var activeWired: {
        for (const device of NetworkService.wiredDevices) {
            if (device.connected)
                return device;
        }
        for (const device of NetworkService.wiredDevices) {
            if (device.hasLink)
                return device;
        }
        return null;
    }
    readonly property bool connectionLimited: NetworkService.captivePortal
                                              || NetworkService.limitedConnectivity || (
                                                  NetworkService.connected
                                                  && NetworkService.connectivityKnown &&
                                                  !NetworkService.internetAvailable)
    readonly property string wiredTitle: {
        if (!root.activeWired)
            return qsTr("Not connected");
        const profile = root.activeWired.nativeNetwork;
        return profile && profile.name ? String(profile.name) : root.activeWired.name;
    }
    readonly property string wiredSupportingText: {
        if (!root.activeWired)
            return qsTr("Not connected");
        if (!root.activeWired.hasLink)
            return qsTr("Network cable unplugged");
        if (!root.activeWired.connected)
            return qsTr("Not connected");
        if (root.activeWired.linkSpeed > 0)
            return qsTr("%1 Mbps").arg(root.activeWired.linkSpeed);
        return qsTr("Connected");
    }

    readonly property string stateMessage: {
        if (NetworkService.lastError.length > 0)
            return NetworkService.lastError;

        if (!NetworkService.available)
            return qsTr("NetworkManager is currently unavailable");

        if (!NetworkService.wifiAvailable)
            return qsTr("No Wi-Fi device detected");

        if (!NetworkService.wifiHardwareEnabled)
            return qsTr("Wi-Fi is blocked by a hardware switch or rfkill");

        if (!NetworkService.wifiEnabled)
            return qsTr("Wi-Fi is off");

        return "";
    }

    function beginInitialLoad() {
        if (!root.isActive || !root.networkUsable || root.initialLoadAttempted)
            return;

        initialLoadTimer.stop();
        root.initialLoadAttempted = true;
        initialLoading = root.availableWifiNetworks.length === 0;
        if (initialLoading)
            initialLoadTimer.restart();
    }

    function finishTransientLoading() {
        initialLoading = false;
        refreshLoading = false;
        initialLoadTimer.stop();
        refreshTimer.stop();
    }

    function updateScanLease() {
        if (isActive && !scanLeaseAcquired) {
            NetworkService.acquireScan("right-sidebar-network");
            scanLeaseAcquired = true;
            Qt.callLater(root.beginInitialLoad);
        } else if (!isActive && scanLeaseAcquired) {
            NetworkService.releaseScan("right-sidebar-network");
            scanLeaseAcquired = false;
            finishTransientLoading();
            root.cancelPassword();
        }
    }

    function requestRefresh() {
        if (!root.canChange || root.refreshLoading)
            return;

        initialLoading = false;
        initialLoadTimer.stop();
        refreshLoading = true;
        refreshTimer.restart();
        NetworkService.requestScan();
    }

    function cancelPassword() {
        if (root.passwordTarget)
            NetworkService.cancelPasswordRequest(root.passwordTarget);
        root.passwordTarget = null;
    }

    function openPortal() {
        WidgetState.closeAllPopups();
        NetworkService.openPublicWifiPortal();
    }

    function savedProfileDetails(profile) {
        const details = [];
        const profileName = String(profile.name || "");
        const ssid = String(profile.ssid || "");
        if (profileName.length > 0 && profileName !== ssid)
            details.push(ssid);

        if (profile.ipv4Method === "manual")
            details.push(qsTr("Manual IPv4"));
        else if (profile.customDns)
            details.push(qsTr("DHCP + custom DNS"));
        else
            details.push(qsTr("Automatic (DHCP)"));
        if (profile.autoconnect)
            details.push(qsTr("Connect automatically"));

        return details.join(" · ");
    }

    function requestForget(network) {
        root.pendingForgetNetwork = network;
        forgetDialog.open();
    }

    function forgetTargetLabel(target) {
        if (!target)
            return "";

        const name = String(target.name || target.ssid || "");
        if (!target.uuid)
            return name;

        const details = root.savedProfileDetails(target);
        return details.length > 0 ? name + " · " + details : name;
    }

    title: qsTr("Network")
    icon: NetworkService.wiredConnected ? "settings_ethernet" : NetworkService.connected ? "network_wifi" :
                                                                                           "wifi_off"
    showBackButton: true
    backAction: () => {
        return WidgetState.quickSettingsView = "settings";
    }
    onIsActiveChanged: updateScanLease()
    onAvailableWifiNetworksChanged: {
        if (root.availableWifiNetworks.length > 0)
            root.finishTransientLoading();
    }
    Component.onCompleted: updateScanLease()
    Component.onDestruction: {
        if (scanLeaseAcquired)
            NetworkService.releaseScan("right-sidebar-network");

        root.cancelPassword();
    }

    Connections {
        function onWifiEnabledChanged() {
            if (!NetworkService.wifiEnabled) {
                root.finishTransientLoading();
                root.cancelPassword();
                root.initialLoadAttempted = false;
            } else if (root.isActive) {
                Qt.callLater(root.beginInitialLoad);
            }
        }
        function onOperationSucceeded(operation) {
            if (operation === "connect")
                root.passwordTarget = null;
        }

        function onOperationFailed(operation, message) {
            if (operation === "connect" && !NetworkService.passwordPromptActive)
                root.passwordTarget = null;
            if (operation === "scan") {
                root.refreshLoading = false;
                refreshTimer.stop();
            }
        }

        target: NetworkService
    }

    Timer {
        id: initialLoadTimer

        interval: 4000
        repeat: false
        onTriggered: root.initialLoading = false
    }

    Timer {
        id: refreshTimer

        interval: 4000
        repeat: false
        onTriggered: root.refreshLoading = false
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Appearance.spacing.small

        SidebarFlickable {
            id: sidebarScroll
            refreshEnabled: root.isActive && root.canChange
            refreshing: root.refreshLoading
            onRefreshRequested: root.requestRefresh()

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: networkContent.implicitHeight + sidebarScroll.contentTopInset

            ColumnLayout {
                id: networkContent
                y: sidebarScroll.contentTopInset

                width: parent.width
                spacing: Metrics.spacingL
                CollapseArea {
                    expanded: root.activeWired !== null
                    spacing: Metrics.spacingL
                    SettingsSection {
                        flat: true
                        Layout.fillWidth: true
                        Layout.topMargin: sidebarScroll.gapFor(0, 1)
                        title: qsTr("Wired network")

                        DeviceRow {
                            iconName: "settings_ethernet"
                            title: root.wiredTitle
                            supportingText: root.wiredSupportingText
                            interactive: NetworkService.wiredConnected && NetworkService.captivePortal
                            onClicked: root.openPortal()
                            trailing: MaterialSymbol {
                                visible: NetworkService.wiredConnected && root.connectionLimited
                                text: NetworkService.captivePortal ? "captive_portal" : "report"
                                iconSize: Appearance.list.trailingIconSize
                                color: Appearance.colors.colOnSurfaceVariant
                            }
                        }
                    }
                }

                CollapseArea {
                    expanded: root.networkUsable && !!NetworkService.activeWifi
                    spacing: Metrics.spacingL
                    SettingsSection {
                        flat: true
                        Layout.fillWidth: true
                        Layout.topMargin: sidebarScroll.gapFor(1, 1)
                        title: qsTr("Wireless network")
                        QuickWifiRow {
                            panel: root
                            Layout.fillWidth: true
                            wifiNetwork: NetworkService.activeWifi
                        }
                    }
                }

                CollapseArea {
                    expanded: root.stateMessage.length > 0
                    spacing: Metrics.spacingL
                    InlineStatusBanner {
                        Layout.topMargin: sidebarScroll.gapFor(2, 1)
                        Layout.fillWidth: true
                        tone: NetworkService.lastError.length > 0 ? "error" : "info"
                        message: root.stateMessage
                    }
                }

                CollapseArea {
                    expanded: root.networkUsable && root.savedWifiProfiles.length > 0
                    spacing: Metrics.spacingL
                    SidebarSection {
                        Layout.topMargin: sidebarScroll.gapFor(3, 1)
                        title: qsTr("Saved networks")

                        ColumnLayout {
                            id: savedPagesRows
                            Layout.fillWidth: true
                            spacing: Appearance.list.gap
                            ContentFade {
                                id: savedPagesFade
                                target: savedPagesRows
                            }
                            Repeater {
                                model: savedPages.items

                                QuickWifiRow {
                                    panel: root
                                    required property var modelData
                                    required property int index
                                    Layout.topMargin: sidebarScroll.gapFor(index, 0.16)
                                    Layout.fillWidth: true
                                    segmentCount: savedPages.items.length
                                    segmentIndex: index
                                    wifiNetwork: modelData
                                }
                            }
                        }
                        ListPagination {
                            id: savedPages
                            onCurrentPageChanged: if (visible && root.foreground)
                                                      savedPagesFade.restart()
                            model: root.savedWifiProfiles
                        }
                    }
                }

                CollapseArea {
                    expanded: root.networkUsable
                    spacing: Metrics.spacingL
                    SettingsSection {
                        flat: true
                        Layout.fillWidth: true
                        Layout.topMargin: sidebarScroll.gapFor(4, 1)
                        title: qsTr("Select network")
                        supportingText: qsTr("%n network(s)", "", root.availableWifiNetworks.length)

                        CollapseArea {
                            expanded: root.initialLoading
                            transitionsEnabled: root.foreground
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 116
                                Column {
                                    anchors.centerIn: parent
                                    spacing: Metrics.spacingL

                                    MaterialLoadingIndicator {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        running: root.initialLoading
                                        accessibleName: qsTr("Searching for available networks")
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: qsTr("Searching for available networks")
                                        color: Appearance.colors.colOnLayer1
                                        font.family: Fonts.ui
                                        font.pixelSize: 12
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: root.availableWifiNetworks
                            QuickWifiRow {
                                panel: root
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                segmentCount: root.availableWifiNetworks.length
                                segmentIndex: index
                                wifiNetwork: modelData
                            }
                        }

                        SettingsRow {
                            iconContainer: false
                            Layout.fillWidth: true
                            visible: !root.initialLoading && !root.refreshLoading
                                     && root.availableWifiNetworks.length === 0
                            iconName: "search_off"
                            title: qsTr("No available networks found")
                        }
                    }
                }

                Item {
                    Layout.topMargin: sidebarScroll.gapFor(4, 1)
                    Layout.fillWidth: true
                    Layout.preferredHeight: Appearance.spacing.small
                }
            }
        }
    }

    MaterialDialog {
        id: forgetDialog

        width: Math.min(320, root.width - 48)
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        dialogTitle: qsTr("Forget network")
        messageText: root.pendingForgetNetwork ? qsTr("This will delete the saved connection for “%1”.").arg(
                                                     root.forgetTargetLabel(root.pendingForgetNetwork)) : ""

        actionsComponent: Component {
            RowLayout {
                spacing: Metrics.spacingS

                Item {
                    Layout.fillWidth: true
                }

                ActionButton {
                    text: qsTr("Cancel")
                    onClicked: {
                        forgetDialog.close();
                        root.pendingForgetNetwork = null;
                    }
                }

                ActionButton {
                    text: qsTr("Forget")
                    enabled: root.canChange
                    onClicked: {
                        const target = root.pendingForgetNetwork;
                        forgetDialog.close();
                        root.pendingForgetNetwork = null;
                        if (target) {
                            if (target.uuid && target.nativeSettings)
                                NetworkService.forgetProfile(target);
                            else
                                NetworkService.forgetNetwork(target);
                        }
                    }
                }
            }
        }
    }

    headerTools: RowLayout {
        spacing: Appearance.spacing.xSmall

        IconButton {
            id: refreshButton
            enabled: root.canChange && !root.refreshLoading
            iconName: "refresh"
            iconSize: 21
            readonly property bool waiting: root.refreshLoading || (NetworkService.busy &&
                                                                    !NetworkService.wifiConnecting)
            iconColor: waiting ? "transparent" : Appearance.colors.colOnLayer2
            accessibleName: qsTr("Refresh network list")
            hoverStateLayerColor: Appearance.colors.colLayer2Hover
            pressedStateLayerColor: Appearance.colors.colLayer2Active
            onClicked: root.requestRefresh()
            InlineBusyIndicator {
                anchors.centerIn: parent
                busy: refreshButton.waiting
            }
        }

        StyledSwitch {
            scale: 0.8
            checked: root.networkUsable
            enabled: NetworkService.available && NetworkService.wifiAvailable
                     && NetworkService.wifiHardwareEnabled && !NetworkService.busy
            Accessible.name: qsTr("Wi-Fi switch")
            onToggled: NetworkService.setWifiEnabled(checked)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var parentModal: null
    property var passwordTarget: null
    property var connectionTarget: null
    readonly property bool wifiAvailable: NetworkService.available && NetworkService.wifiAvailable
                                          && NetworkService.wifiHardwareEnabled
    readonly property bool contentEnabled: root.wifiAvailable && NetworkService.wifiEnabled
    readonly property Item searchLeaf: root.contentEnabled ? scroll : masterSwitch
    readonly property var activeNetwork: root.contentEnabled ? NetworkService.activeWifi : null
    readonly property var activeProfile: {
        if (!root.activeNetwork)
            return null;

        const profiles = root.activeNetwork.profiles;
        if (profiles.length === 1)
            return profiles[0];

        const uuid = connectionInformation.runtimeMatchesActive
              ? NetworkService.runtimeDetails.connectionUuid : "";
        return profiles.find(profile => uuid && profile.uuid === uuid) || null;
    }
    readonly property var knownNetworks: NetworkService.nearbyWifiNetworks.filter(network => !network.active
                                                                                             && network.known)
    readonly property var nearbyNetworks: NetworkService.nearbyWifiNetworks.filter(network => !network.active
                                                                                              && !network.known)
    readonly property bool multipleWifiDevices: NetworkService.wifiDevices.length > 1
    readonly property string unavailableReason: {
        if (!NetworkService.available)
            return qsTr("Network service unavailable");
        if (!NetworkService.wifiAvailable)
            return qsTr("No wireless adapter detected");
        if (!NetworkService.wifiHardwareEnabled)
            return qsTr("Disabled by a hardware switch or rfkill");
        return "";
    }

    function wifiIcon(network) {
        if (network.strength >= 80)
            return network.isSecure ? "wifi_lock" : "signal_wifi_4_bar";
        if (network.strength >= 60)
            return network.isSecure ? "network_wifi_locked" : "network_wifi";
        if (network.strength >= 40)
            return network.isSecure ? "network_wifi_3_bar_locked" : "network_wifi_3_bar";
        if (network.strength >= 20)
            return network.isSecure ? "network_wifi_2_bar_locked" : "network_wifi_2_bar";
        return network.isSecure ? "network_wifi_1_bar_locked" : "network_wifi_1_bar";
    }

    function wifiDetails(network) {
        const details = [qsTr("Signal %1%").arg(network.strength)];
        if (root.multipleWifiDevices)
            details.push(network.deviceName);
        if (network.active && connectionInformation.connectivityException)
            details.push(connectionInformation.connectivityException);
        return details.join(" · ");
    }

    function clearPassword() {
        if (root.passwordTarget)
            NetworkService.cancelPasswordRequest(root.passwordTarget);
        nearbyPassword.text = "";
        nearbyPassword.passwordVisible = false;
        root.passwordTarget = null;
    }

    function showRequestedPassword() {
        const target = root.connectionTarget;
        if (!target || NetworkService.passwordRequestSsid !== target.ssid
                || NetworkService.passwordRequestDeviceName !== target.deviceName)
            return;

        root.passwordTarget = target;
        root.connectionTarget = null;
        scroll.cancelFlick();
        scroll.contentY = scroll.originY;
        nearbyPassword.fieldItem.forceActiveFocus();
    }

    function connectNetwork(network) {
        root.clearPassword();
        root.connectionTarget = network;
        NetworkService.connectToWifiNetwork(network);
        root.showRequestedPassword();
    }

    function submitPassword() {
        if (!root.passwordTarget || nearbyPassword.text.length < 8 || NetworkService.busy)
            return;

        root.connectionTarget = root.passwordTarget;
        const password = nearbyPassword.text;
        root.clearPassword();
        NetworkService.changePassword(root.connectionTarget, password);
    }

    function closeChildWindows() {
        configWindow.dismiss();
    }

    onContentEnabledChanged: {
        if (!root.contentEnabled) {
            root.clearPassword();
            root.connectionTarget = null;
            root.closeChildWindows();
            scroll.contentY = scroll.originY;
        }
    }
    Component.onCompleted: {
        NetworkService.acquireScan("control-center-network");
    }
    Component.onDestruction: {
        root.clearPassword();
        NetworkService.releaseScan("control-center-network");
    }

    Connections {
        target: NetworkService

        function onOperationSucceeded(operation) {
            if (operation === "connect")
                root.connectionTarget = null;
        }

        function onOperationFailed(operation, message) {
            if (operation === "connect") {
                root.showRequestedPassword();
                root.connectionTarget = null;
            }
        }
    }

    Timer {
        id: initialLoadTimer

        interval: 4000
        running: root.contentEnabled
    }

    SettingMasterSwitch {
        id: masterSwitch

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        title: qsTr("Wi-Fi")
        checked: NetworkService.wifiEnabled
        enabled: root.wifiAvailable && !NetworkService.busy
        onToggled: value => NetworkService.setWifiEnabled(value)

        SettingsSearchAnchor {
            target: masterSwitch
            declaration:
                '{"id":"general.network.section.wi-fi","route":"general.network","title":"Wi-Fi","context":"NetworkPage","icon":"wifi","aliases":[]}'
        }
    }

    ColumnLayout {
        id: statusArea

        anchors.top: masterSwitch.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: masterSwitch.width
        spacing: Metrics.spacingS

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: message.length > 0
            tone: "error"
            message: NetworkService.lastError
        }

        InlineStatusBanner {
            Layout.fillWidth: true
            visible: message.length > 0
            tone: NetworkService.available ? "warning" : "error"
            message: root.unavailableReason
        }
    }

    Component {
        id: wifiDelegate

        SettingsRow {
            id: wifiRow

            required property int index
            required property var modelData

            readonly property int activeOffset: modelData.known && root.activeNetwork ? 1 : 0

            segmentIndex: index + activeOffset
            segmentCount: modelData.known ? root.knownNetworks.length + activeOffset :
                                            root.nearbyNetworks.length
            Layout.fillWidth: true
            iconName: root.wifiIcon(modelData)
            title: modelData.ssid
            supportingText: root.wifiDetails(modelData)
            interactive: !NetworkService.busy
            onClicked: root.connectNetwork(modelData)

            trailing: InlineBusyIndicator {
                busy: NetworkService.wifiConnecting && NetworkService.connectTargetSsid
                      === wifiRow.modelData.ssid && NetworkService.connectTargetDeviceName
                      === wifiRow.modelData.deviceName
            }
        }
    }

    StyledFlickable {
        id: scroll

        anchors.top: statusArea.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        visible: root.contentEnabled
        contentWidth: width
        contentHeight: contentColumn.y + contentColumn.implicitHeight + Metrics.pageMargin

        ColumnLayout {
            id: contentColumn

            width: masterSwitch.width
            x: masterSwitch.x
            y: Metrics.spacingL
            spacing: Metrics.spacingL

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.passwordTarget !== null
                spacing: Metrics.spacingXS

                OutlinedTextField {
                    id: nearbyPassword

                    Layout.fillWidth: true
                    labelText: root.passwordTarget ? qsTr("Password for %1").arg(root.passwordTarget.ssid) :
                                                     qsTr("Password")
                    passwordToggle: true
                    errorText: text.length > 0 && text.length < 8 ? qsTr(
                                                                        "Password must be at least 8 characters") :
                                                                    ""
                    onAccepted: root.submitPassword()
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight

                    ActionButton {
                        text: qsTr("Cancel")
                        onClicked: root.clearPassword()
                    }

                    ActionButton {
                        text: qsTr("Connect")
                        filled: true
                        enabled: nearbyPassword.text.length >= 8 && !NetworkService.busy
                        onClicked: root.submitPassword()
                    }
                }
            }

            SettingsSection {
                Layout.fillWidth: true
                visible: root.activeNetwork !== null || root.knownNetworks.length > 0
                title: qsTr("Available networks")
                contentSpacing: Appearance.list.gap

                SettingsRow {
                    Layout.fillWidth: true
                    visible: root.activeNetwork !== null
                    segmentIndex: 0
                    segmentCount: root.knownNetworks.length + 1
                    iconName: root.activeNetwork ? root.wifiIcon(root.activeNetwork) : "wifi"
                    title: root.activeNetwork ? root.activeNetwork.ssid : ""
                    supportingText: root.activeNetwork ? root.wifiDetails(root.activeNetwork) : ""
                    interactive: root.activeProfile !== null
                    highlighted: true
                    onClicked: configWindow.openProfile(root.activeProfile, "")

                    trailing: MaterialSymbol {
                        visible: root.activeProfile !== null
                        text: "settings"
                        iconSize: Metrics.iconS
                        color: Appearance.colors.colOnPrimaryContainer
                    }
                }

                Repeater {
                    model: root.contentEnabled ? root.knownNetworks : []
                    delegate: wifiDelegate
                }
            }

            SettingsSection {
                Layout.fillWidth: true
                title: qsTr("Nearby networks")
                contentSpacing: Appearance.list.gap
                headerTrailing: InlineBusyIndicator {
                    busy: initialLoadTimer.running && root.nearbyNetworks.length === 0
                    Accessible.ignored: !busy
                    Accessible.name: qsTr("Searching for nearby networks")
                }

                Repeater {
                    model: root.contentEnabled ? root.nearbyNetworks : []
                    delegate: wifiDelegate
                }

                SettingsRow {
                    Layout.fillWidth: true
                    visible: root.nearbyNetworks.length === 0
                    opacity: initialLoadTimer.running ? 0 : 1
                    Accessible.ignored: initialLoadTimer.running
                    iconName: "search_off"
                    title: qsTr("No nearby networks found")
                }
            }

            SettingsSection {
                id: otherSettings

                Layout.fillWidth: true
                contentSpacing: Appearance.list.gap
                SettingsSearchAnchor {
                    target: root.contentEnabled ? otherSettings : masterSwitch
                    declaration:
                        '{"id":"general.network.section.other-settings","route":"general.network","title":"Other settings","context":"NetworkPage","icon":"wifi","aliases":[]}'
                }

                SettingsRow {
                    Layout.fillWidth: true
                    iconName: "bookmark"
                    title: qsTr("Saved networks")
                    interactive: true
                    onClicked: configWindow.openSavedNetworks()

                    trailing: MaterialSymbol {
                        text: "chevron_right"
                        iconSize: Metrics.iconS
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }

                SettingsRow {
                    Layout.fillWidth: true
                    iconName: "add"
                    title: qsTr("Add network")
                    interactive: true
                    onClicked: configWindow.openAddNetwork()

                    trailing: MaterialSymbol {
                        text: "chevron_right"
                        iconSize: Metrics.iconS
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }

            NetworkConnectionInfo {
                id: connectionInformation

                Layout.fillWidth: true
                activeNetwork: root.activeNetwork

                SettingsSearchAnchor {
                    target: root.activeNetwork ? connectionInformation : masterSwitch
                    declaration:
                        '{"id":"general.network.section.connection-information","route":"general.network","title":"Connection information","context":"NetworkPage","icon":"wifi","aliases":[]}'
                }
            }
        }
    }

    NetworkConfigWindow {
        id: configWindow

        parentModal: root.parentModal
    }
}

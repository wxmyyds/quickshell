import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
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
    readonly property bool networkUsable: NetworkService.available && NetworkService.wifiAvailable
                                          && NetworkService.wifiEnabled
    readonly property var savedWifiProfiles: NetworkService.savedWifiProfiles
    readonly property var availableWifiNetworks: NetworkService.availableWifiNetworks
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
                                              || NetworkService.limitedConnectivity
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
        if (root.activeWired.linkSpeed > 0)
            return qsTr("%1 Mbps").arg(root.activeWired.linkSpeed);
        return qsTr("Connected");
    }
    readonly property bool linearLoading: NetworkService.busy && !refreshLoading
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
        initialLoading = NetworkService.availableWifiNetworks.length === 0;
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
            NetworkService.cancelPasswordRequest(null);
        }
    }

    function requestRefresh() {
        if (!root.networkUsable || root.refreshLoading)
            return;

        initialLoading = false;
        initialLoadTimer.stop();
        refreshLoading = true;
        refreshTimer.restart();
        NetworkService.requestScan();
    }

    // Wi-Fi signal glyphs follow signal strength and append a lock for
    // protected networks.
    function wifiSignalIcon(strength, secure) {
        const value = Number(strength) || 0;
        const locked = !!secure;
        if (value >= 80)
            return locked ? "wifi_lock" : "signal_wifi_4_bar";

        if (value >= 60)
            return locked ? "network_wifi_locked" : "network_wifi";

        if (value >= 40)
            return locked ? "network_wifi_3_bar_locked" : "network_wifi_3_bar";

        if (value >= 20)
            return locked ? "network_wifi_2_bar_locked" : "network_wifi_2_bar";

        return locked ? "network_wifi_1_bar_locked" : "network_wifi_1_bar";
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
        if (NetworkService.availableWifiNetworks.length > 0)
            root.finishTransientLoading();
    }
    Component.onCompleted: updateScanLease()
    Component.onDestruction: {
        if (scanLeaseAcquired)
            NetworkService.releaseScan("right-sidebar-network");

        NetworkService.cancelPasswordRequest(null);
    }

    Connections {
        function onWifiEnabledChanged() {
            if (!NetworkService.wifiEnabled)
                root.finishTransientLoading();
            else if (root.isActive)
                Qt.callLater(root.beginInitialLoad);
        }

        function onOperationFailed(operation, message) {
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

        ProgressBar {
            Layout.fillWidth: true
            Layout.preferredHeight: root.linearLoading ? 4 : 0
            opacity: root.linearLoading ? 1 : 0
            indeterminate: true
            Material.accent: Appearance.colors.colPrimary

            Behavior on Layout.preferredHeight {
                ElementMoveAnimation {}
            }

            Behavior on opacity {
                ElementMoveAnimation {}
            }
        }

        SidebarFlickable {
            id: sidebarScroll
            refreshEnabled: root.isActive && root.networkUsable && !NetworkService.busy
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
                SettingsSection {
                    flat: true
                    Layout.fillWidth: true
                    Layout.topMargin: sidebarScroll.gapFor(0, 1)
                    visible: root.activeWired !== null
                    title: qsTr("Wired network")

                    SettingsRow {
                        iconContainer: false
                        Layout.fillWidth: true
                        iconName: "settings_ethernet"
                        iconFill: 1
                        title: root.wiredTitle
                        supportingText: root.wiredSupportingText
                        accented: true

                        trailing: RowLayout {
                            spacing: Appearance.spacing.xSmall

                            MaterialSymbol {
                                visible: root.connectionLimited
                                text: "report"
                                iconSize: 19
                                fill: 1
                                color: Appearance.colors.colOnSurface
                            }

                            MaterialSymbol {
                                visible: NetworkService.captivePortal
                                text: "captive_portal"
                                iconSize: 19
                                color: Appearance.colors.colOnLayer1
                                TapHandler {
                                    onTapped: {
                                        WidgetState.closeAllPopups();
                                        NetworkService.openPublicWifiPortal();
                                    }
                                }
                            }
                        }
                    }
                }

                SettingsSection {
                    flat: true
                    Layout.fillWidth: true
                    Layout.topMargin: sidebarScroll.gapFor(1, 1)
                    visible: NetworkService.activeWifi !== null
                    title: qsTr("Wireless network")

                    WifiNetworkItem {
                        Layout.fillWidth: true
                        accented: true
                        wifiNetwork: NetworkService.activeWifi

                        trailingExtra: MaterialSymbol {
                            visible: root.connectionLimited
                            text: "report"
                            iconSize: 19
                            fill: 1
                            color: Appearance.colors.colOnSurface
                        }
                    }
                }

                InlineStatusBanner {
                    Layout.topMargin: sidebarScroll.gapFor(2, 1)
                    Layout.fillWidth: true
                    visible: root.stateMessage.length > 0
                    tone: NetworkService.lastError.length > 0 ? "error" : "info"
                    message: root.stateMessage
                }

                SidebarSection {
                    Layout.topMargin: sidebarScroll.gapFor(3, 1)
                    visible: root.networkUsable && root.savedWifiProfiles.length > 0
                    title: qsTr("Saved networks")

                    Repeater {
                        model: savedPages.items

                        SavedWifiProfileItem {
                            required property var modelData
                            required property int index
                            Layout.topMargin: sidebarScroll.gapFor(index, 0.16)

                            Layout.fillWidth: true
                            profile: modelData
                        }
                    }
                    ListPagination {
                        id: savedPages
                        model: root.savedWifiProfiles
                    }
                }

                SettingsSection {
                    flat: true
                    Layout.fillWidth: true
                    Layout.topMargin: sidebarScroll.gapFor(4, 1)
                    title: qsTr("Select network")
                    visible: root.networkUsable
                    supportingText: qsTr("%n network(s)", "", NetworkService.availableWifiNetworks.length)

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.initialLoading ? 116 : 0
                        visible: root.initialLoading
                        opacity: root.initialLoading ? 1 : 0
                        clip: true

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

                        Behavior on Layout.preferredHeight {
                            ElementMoveAnimation {}
                        }

                        Behavior on opacity {
                            ElementMoveAnimation {}
                        }
                    }

                    Repeater {
                        model: NetworkService.availableWifiNetworks
                        WifiNetworkItem {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            segmentCount: NetworkService.availableWifiNetworks.length
                            segmentIndex: index
                            wifiNetwork: modelData
                        }
                    }

                    SettingsRow {
                        iconContainer: false
                        Layout.fillWidth: true
                        visible: !root.initialLoading && !root.refreshLoading
                                 && NetworkService.availableWifiNetworks.length === 0
                        iconName: "search_off"
                        title: qsTr("No available networks found")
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
            enabled: root.networkUsable && !root.refreshLoading
            iconName: "refresh"
            iconSize: 21
            iconColor: Appearance.colors.colOnLayer2
            accessibleName: qsTr("Refresh network list")
            hoverStateLayerColor: Appearance.colors.colLayer2Hover
            pressedStateLayerColor: Appearance.colors.colLayer2Active
            onClicked: root.requestRefresh()
        }

        StyledSwitch {
            scale: 0.8
            checked: NetworkService.wifiEnabled
            enabled: NetworkService.available && NetworkService.wifiAvailable
                     && NetworkService.wifiHardwareEnabled && !NetworkService.busy
            Accessible.name: qsTr("Wi-Fi switch")
            onToggled: NetworkService.setWifiEnabled(checked)
        }
    }

    component SavedWifiProfileItem: Rectangle {
        id: profileRoot

        required property var profile
        readonly property bool targetBusy: NetworkService.connectTargetUuid.length > 0
                                           && NetworkService.connectTargetUuid === String(profile.uuid || "")

        implicitHeight: 64
        radius: Appearance.rounding.normal
        color: "transparent"

        SettingsRow {
            iconContainer: false
            anchors.fill: parent
            iconName: root.wifiSignalIcon(profile.strength, profile.isSecure)
            iconFill: 1
            title: profile.name || profile.ssid
            supportingText: root.savedProfileDetails(profile)
            interactive: !NetworkService.busy
            onClicked: NetworkService.connectProfile(profileRoot.profile)

            trailing: RowLayout {
                spacing: Appearance.spacing.xSmall

                MaterialSymbol {
                    visible: profileRoot.targetBusy
                    text: "progress_activity"
                    iconSize: 19
                    color: Appearance.colors.colPrimary

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 850
                        loops: Animation.Infinite
                        running: profileRoot.targetBusy
                    }
                }

                IconButton {
                    controlSize: 36
                    enabled: !NetworkService.busy
                    iconName: "more_vert"
                    iconSize: 19
                    iconColor: Appearance.colors.colOnLayer2
                    accessibleName: qsTr("Network action")
                    hoverStateLayerColor: Appearance.colors.colLayer3Hover
                    pressedStateLayerColor: Appearance.colors.colLayer3Active
                    onClicked: profileMenu.open()

                    StyledMenu {
                        id: profileMenu

                        StyledMenuItem {
                            iconName: "delete"
                            destructive: true
                            text: qsTr("Forget network")
                            onTriggered: {
                                root.pendingForgetNetwork = profileRoot.profile;
                                forgetDialog.open();
                            }
                        }
                    }
                }
            }
        }
    }

    component WifiNetworkItem: Rectangle {
        id: itemRoot

        required property var wifiNetwork
        default property alias trailingExtra: trailingSlot.data
        property bool accented: false
        property int segmentIndex: -1
        property int segmentCount: -1
        property bool showPassword: false
        readonly property bool networkActive: !!wifiNetwork && !!wifiNetwork.active
        readonly property bool networkSecure: !!wifiNetwork && !!wifiNetwork.isSecure
        readonly property bool networkKnown: !!wifiNetwork && !!wifiNetwork.known
        readonly property bool networkAskingPassword: !!wifiNetwork && !!wifiNetwork.askingPassword
        readonly property int networkStrength: wifiNetwork ? Number(wifiNetwork.strength) || 0 : 0
        readonly property bool targetBusy: !!wifiNetwork && NetworkService.wifiConnectTarget
                                           && NetworkService.wifiConnectTarget.ssid === wifiNetwork.ssid
        readonly property real promptHeight: networkAskingPassword ? passwordContent.implicitHeight
                                                                     + Appearance.spacing.medium : 0

        function submitPassword() {
            const password = passwordField.text;
            if (password.length === 0)
                return;

            passwordField.text = "";
            passwordField.focus = false;
            showPassword = false;
            NetworkService.changePassword(wifiNetwork, password);
        }

        implicitHeight: 64 + promptHeight
        height: implicitHeight
        radius: 0
        clip: true
        color: "transparent"
        onNetworkAskingPasswordChanged: {
            if (!networkAskingPassword) {
                passwordField.text = "";
                passwordField.focus = false;
                showPassword = false;
            }
        }

        SettingsRow {
            iconContainer: false
            height: 64
            accented: itemRoot.accented
            segmentIndex: itemRoot.segmentIndex
            segmentCount: itemRoot.segmentCount
            iconName: root.wifiSignalIcon(itemRoot.networkStrength, itemRoot.networkSecure)
            iconFill: 1
            title: wifiNetwork ? wifiNetwork.ssid : ""
            supportingText: networkActive ? qsTr("Connected · ") + itemRoot.networkStrength + "%" : (
                                                networkKnown ? qsTr("Saved · ") : "") + (networkSecure ? (
                                                                                                             wifiNetwork
                                                                                                             ? wifiNetwork.security :
                                                                                                               "") : qsTr(
                                                                                                             "Open network"))
                                            + " · " + itemRoot.networkStrength + "%"
            interactive: !NetworkService.busy && !networkAskingPassword
            highlighted: networkActive
            onClicked: NetworkService.connectToWifiNetwork(itemRoot.wifiNetwork)

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }

            trailing: RowLayout {
                spacing: Appearance.spacing.xSmall

                RowLayout {
                    id: trailingSlot

                    visible: children.length > 0
                    spacing: Appearance.spacing.xSmall
                }

                MaterialSymbol {
                    visible: itemRoot.targetBusy
                    text: "progress_activity"
                    iconSize: 19
                    color: Appearance.colors.colPrimary

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 850
                        loops: Animation.Infinite
                        running: itemRoot.targetBusy
                    }
                }

                IconButton {
                    visible: itemRoot.networkKnown
                    controlSize: 36
                    enabled: !NetworkService.busy
                    iconName: "more_vert"
                    iconSize: 19
                    iconColor: Appearance.colors.colOnLayer2
                    accessibleName: qsTr("Network action")
                    hoverStateLayerColor: Appearance.colors.colLayer3Hover
                    pressedStateLayerColor: Appearance.colors.colLayer3Active
                    onClicked: networkMenu.open()

                    StyledMenu {
                        id: networkMenu

                        StyledMenuItem {
                            visible: itemRoot.networkActive
                            iconName: "link_off"
                            text: qsTr("Disconnect")
                            onTriggered: NetworkService.disconnectNetwork(itemRoot.wifiNetwork)
                        }

                        StyledMenuItem {
                            iconName: "delete"
                            destructive: true
                            text: qsTr("Forget network")
                            onTriggered: {
                                root.pendingForgetNetwork = itemRoot.wifiNetwork;
                                forgetDialog.open();
                            }
                        }
                    }
                }
            }
        }

        Item {
            height: itemRoot.promptHeight
            opacity: itemRoot.networkAskingPassword ? 1 : 0
            clip: true

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                topMargin: 64
            }

            ColumnLayout {
                id: passwordContent

                spacing: Metrics.spacingL

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: Appearance.spacing.medium
                    rightMargin: Appearance.spacing.medium
                    topMargin: Appearance.spacing.small
                }

                MaterialTextField {
                    id: passwordField

                    Layout.fillWidth: true
                    placeholderText: qsTr("Network password")
                    echoMode: itemRoot.showPassword ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData
                    enabled: !NetworkService.busy
                    onAccepted: itemRoot.submitPassword()

                    trailingContent: Component {
                        IconButton {
                            anchors.fill: parent
                            enabled: !NetworkService.busy
                            iconName: itemRoot.showPassword ? "visibility_off" : "visibility"
                            iconSize: 20
                            iconColor: Appearance.colors.colOnLayer1
                            accessibleName: itemRoot.showPassword ? qsTr("Hide password") : qsTr(
                                                                        "Show password")
                            hoverStateLayerColor: Appearance.colors.colLayer1Hover
                            pressedStateLayerColor: Appearance.colors.colLayer1Active
                            onClicked: itemRoot.showPassword = !itemRoot.showPassword
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Metrics.spacingL

                    Item {
                        Layout.fillWidth: true
                    }

                    ActionButton {
                        text: qsTr("Cancel")
                        onClicked: NetworkService.cancelPasswordRequest(itemRoot.wifiNetwork)
                    }

                    ActionButton {
                        text: qsTr("Connect")
                        filled: true
                        onClicked: itemRoot.submitPassword()
                    }
                }
            }

            Behavior on height {
                ElementMoveAnimation {}
            }

            Behavior on opacity {
                ElementMoveAnimation {}
            }
        }

        Behavior on height {
            ElementMoveAnimation {}
        }

        Behavior on color {
            ColorAnimation {
                duration: Appearance.animation.expressiveFastEffects.duration
            }
        }
    }
}

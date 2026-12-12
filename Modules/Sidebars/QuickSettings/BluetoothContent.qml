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
    readonly property bool isActive: root.foreground && WidgetState.quickSettingsView === "bluetooth"
    property bool discoveryLeaseAcquired: false
    property bool initialLoadAttempted: false
    property bool initialLoading: false
    property bool refreshLoading: false
    property var pendingForgetDevice: null
    property string detailAddress: ""
    property string detailAdapterId: ""
    readonly property bool detailOpen: root.detailAddress.length > 0
    readonly property var detailDevice: root.resolveDetailDevice()
    readonly property bool linearLoading: BluetoothService.busy && !refreshLoading
    readonly property string stateMessage: {
        if (BluetoothService.lastError.length > 0)
            return BluetoothService.lastError;

        if (!BluetoothService.available)
            return qsTr("No Bluetooth adapter detected or BlueZ is unavailable");

        if (!BluetoothService.enabled)
            return qsTr("Bluetooth is off");

        if (!root.initialLoading && !root.refreshLoading && BluetoothService.devices.length === 0)
            return qsTr("No Bluetooth devices discovered yet");

        return "";
    }

    function beginInitialLoad() {
        if (!root.isActive || !BluetoothService.available || !BluetoothService.enabled
                || root.initialLoadAttempted)
            return;

        initialLoadTimer.stop();
        root.initialLoadAttempted = true;
        root.initialLoading = BluetoothService.availableDevices.length === 0;
        if (root.initialLoading)
            initialLoadTimer.restart();
    }

    function finishInitialLoad() {
        initialLoading = false;
        initialLoadTimer.stop();
    }

    function finishTransientLoading() {
        finishInitialLoad();
        refreshLoading = false;
        refreshTimer.stop();
    }

    function updateDiscoveryLease() {
        if (isActive && !discoveryLeaseAcquired) {
            BluetoothService.acquireDiscovery("right-sidebar-bluetooth");
            discoveryLeaseAcquired = true;
            Qt.callLater(root.beginInitialLoad);
        } else if (!isActive && discoveryLeaseAcquired) {
            BluetoothService.releaseDiscovery("right-sidebar-bluetooth");
            discoveryLeaseAcquired = false;
            finishTransientLoading();
        }
    }

    function restartDiscoveryLease() {
        if (!root.discoveryLeaseAcquired || !BluetoothService.enabled || root.refreshLoading)
            return;

        finishInitialLoad();
        BluetoothService.releaseDiscovery("right-sidebar-bluetooth");
        BluetoothService.acquireDiscovery("right-sidebar-bluetooth");
        refreshLoading = true;
        refreshTimer.restart();
    }

    function deviceSupportingText(device) {
        const states = [];
        if (device.blocked)
            states.push(qsTr("Blocked"));
        else if (device.pairing)
            states.push(qsTr("Pairing"));
        else if (device.connected)
            states.push(qsTr("Connected"));
        else if (device.paired || device.bonded)
            states.push(qsTr("Paired"));
        else
            states.push(qsTr("Available devices"));
        if (device.batteryAvailable)
            states.push(qsTr("Battery %1%").arg(device.batteryLevel));

        return states.join(" · ");
    }

    function resolveDetailDevice() {
        if (root.detailAddress.length === 0)
            return null;

        const found = BluetoothService.devices.find(candidate => {
            return String(candidate.address || "") === root.detailAddress && (root.detailAdapterId.length
                                                                              === 0 || String(
                                                                                  candidate.adapterId || "")
                                                                              === root.detailAdapterId);
        });
        return found || null;
    }

    function openDevice(device) {
        if (!device)
            return;

        root.detailAddress = String(device.address || "");
        root.detailAdapterId = String(device.adapterId || "");
    }

    function closeDetail() {
        root.detailAddress = "";
        root.detailAdapterId = "";
    }

    onDetailDeviceChanged: {
        if (root.detailOpen && root.detailDevice === null)
            root.closeDetail();
    }

    Connections {
        function onOperationSucceeded(operation) {
            if (operation === "forget" && root.detailOpen)
                root.closeDetail();
        }

        target: BluetoothService
    }

    title: root.detailOpen && root.detailDevice ? root.detailDevice.name : qsTr("Bluetooth")
    icon: "bluetooth"
    showBackButton: true
    backAction: () => {
        if (root.detailOpen) {
            root.closeDetail();
            return;
        }
        return WidgetState.quickSettingsView = "settings";
    }
    onIsActiveChanged: updateDiscoveryLease()
    Component.onCompleted: updateDiscoveryLease()
    Component.onDestruction: {
        if (discoveryLeaseAcquired)
            BluetoothService.releaseDiscovery("right-sidebar-bluetooth");
    }

    Connections {
        function onAvailableDevicesChanged() {
            if (BluetoothService.availableDevices.length > 0)
                root.finishInitialLoad();
        }

        function onEnabledChanged() {
            if (!BluetoothService.enabled)
                root.finishTransientLoading();
            else if (root.isActive)
                Qt.callLater(root.beginInitialLoad);
        }

        function onOperationFailed(operation, message) {
            if (operation === "discovery") {
                root.refreshLoading = false;
                refreshTimer.stop();
            }
        }

        target: BluetoothService
    }

    Timer {
        id: initialLoadTimer

        interval: 4000
        repeat: false
        onTriggered: root.initialLoading = false
    }

    Timer {
        id: refreshTimer

        interval: 1600
        repeat: false
        onTriggered: root.refreshLoading = false
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.detailOpen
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
            refreshEnabled: root.isActive && BluetoothService.available && BluetoothService.enabled &&
                            !BluetoothService.busy
            refreshing: root.refreshLoading
            onRefreshRequested: root.restartDiscoveryLease()

            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: bluetoothContent.implicitHeight + sidebarScroll.contentTopInset

            ColumnLayout {
                id: bluetoothContent
                y: sidebarScroll.contentTopInset

                width: parent.width
                spacing: Metrics.spacingL
                InlineStatusBanner {
                    Layout.topMargin: sidebarScroll.gapFor(0, 1)
                    Layout.fillWidth: true
                    visible: root.stateMessage.length > 0
                    tone: BluetoothService.lastError.length > 0 ? "error" : "info"
                    message: root.stateMessage
                }

                DeviceSection {
                    Layout.topMargin: sidebarScroll.gapFor(1, 1)

                    Layout.fillWidth: true
                    visible: BluetoothService.enabled && BluetoothService.connectedDevices.length > 0
                    sectionTitle: qsTr("Connected")
                    devicesModel: BluetoothService.connectedDevices
                    category: "connected"
                }

                DeviceSection {
                    Layout.topMargin: sidebarScroll.gapFor(2, 1)

                    Layout.fillWidth: true
                    visible: BluetoothService.enabled && BluetoothService.pairedDevices.length > 0
                    sectionTitle: qsTr("Paired")
                    devicesModel: BluetoothService.pairedDevices
                    category: "paired"
                }

                SettingsSection {
                    flat: true
                    Layout.fillWidth: true
                    Layout.topMargin: sidebarScroll.gapFor(3, 1)
                    visible: BluetoothService.enabled
                    title: qsTr("Available devices")

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.initialLoading
                                                && BluetoothService.availableDevices.length === 0 ? 116 : 0
                        opacity: root.initialLoading ? 1 : 0
                        clip: true

                        Column {
                            anchors.centerIn: parent
                            spacing: Metrics.spacingL

                            MaterialLoadingIndicator {
                                anchors.horizontalCenter: parent.horizontalCenter
                                running: root.initialLoading
                                accessibleName: qsTr("Searching for available Bluetooth devices")
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: qsTr("Searching for nearby devices")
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
                        model: availablePages.items
                        BluetoothDeviceRow {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            Layout.topMargin: sidebarScroll.gapFor(index, 0.18)
                            deviceData: modelData
                            deviceCategory: "available"
                        }
                    }
                    ListPagination {
                        id: availablePages
                        model: BluetoothService.availableDevices
                    }

                    SettingsRow {
                        Layout.fillWidth: true
                        visible: !root.initialLoading && !root.refreshLoading
                                 && BluetoothService.availableDevices.length === 0
                        iconName: "search_off"
                        title: qsTr("No available devices found")
                    }
                }

                SettingsSection {
                    flat: true
                    Layout.fillWidth: true
                    Layout.topMargin: sidebarScroll.gapFor(4, 1)
                    title: qsTr("Adapters")
                    supportingText: BluetoothService.discovering ? qsTr("Searching for nearby devices") :
                                                                   BluetoothService.enabled ? qsTr(
                                                                                                  "Device discovery is paused") :
                                                                                              qsTr("Turn on Bluetooth to start discovery")

                    Repeater {
                        model: adapterPages.items

                        SettingsRow {
                            required property var modelData
                            required property int index
                            Layout.topMargin: sidebarScroll.gapFor(index, 0.16)

                            Layout.fillWidth: true
                            iconName: modelData.blocked ? "bluetooth_disabled" : "settings_bluetooth"
                            title: modelData.name || modelData.id || qsTr("Bluetooth adapter")
                            supportingText: modelData.blocked ? qsTr("Blocked by rfkill") : modelData.enabled
                                                                ? modelData.state : qsTr("Off")
                            highlighted: modelData.enabled

                            trailing: StyledSwitch {
                                scale: 0.72
                                checked: modelData.enabled
                                enabled: !modelData.blocked && !BluetoothService.busy
                                Accessible.name: qsTr("Toggle adapter ") + (modelData.name || modelData.id)
                                onToggled: BluetoothService.setAdapterEnabled(modelData, checked)
                            }
                        }
                    }
                    ListPagination {
                        id: adapterPages
                        model: BluetoothService.adapters
                    }

                    SettingsRow {
                        Layout.fillWidth: true
                        visible: BluetoothService.available
                        iconName: "visibility"
                        title: qsTr("Allow discovery")
                        supportingText: qsTr("Let nearby devices find this computer")
                        enabled: BluetoothService.enabled

                        trailing: StyledSwitch {
                            scale: 0.72
                            checked: BluetoothService.discoverable
                            enabled: BluetoothService.enabled && !BluetoothService.busy
                            Accessible.name: qsTr("Bluetooth discoverability")
                            onToggled: BluetoothService.setDiscoverable(checked)
                        }
                    }

                    SettingsRow {
                        Layout.fillWidth: true
                        visible: BluetoothService.available
                        iconName: "handshake"
                        title: qsTr("Allow pairing")
                        supportingText: ""
                        enabled: BluetoothService.enabled

                        trailing: StyledSwitch {
                            scale: 0.72
                            checked: BluetoothService.pairable
                            enabled: BluetoothService.enabled && !BluetoothService.busy
                            Accessible.name: qsTr("Bluetooth pairing")
                            onToggled: BluetoothService.setPairable(checked)
                        }
                    }
                }

                Item {
                    Layout.topMargin: sidebarScroll.gapFor(5, 1)

                    Layout.fillWidth: true
                    Layout.preferredHeight: Appearance.spacing.small
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.detailOpen
        spacing: Metrics.spacingL

        SidebarFlickable {
            id: detailScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: detailContent.implicitHeight + detailScroll.contentTopInset

            ColumnLayout {
                id: detailContent
                y: detailScroll.contentTopInset
                width: parent.width
                spacing: Metrics.spacingL

                InlineStatusBanner {
                    Layout.topMargin: detailScroll.gapFor(0, 1)
                    Layout.fillWidth: true
                    visible: BluetoothService.lastError.length > 0
                    tone: "error"
                    message: BluetoothService.lastError
                }

                SidebarSection {
                    Layout.topMargin: detailScroll.gapFor(1, 1)
                    visible: root.detailDevice !== null

                    SettingsRow {
                        Layout.fillWidth: true
                        iconName: root.detailDevice ? BluetoothDeviceIcon.iconName(root.detailDevice) :
                                                      "bluetooth"
                        title: root.detailDevice ? root.deviceSupportingText(root.detailDevice) : ""
                        highlighted: root.detailDevice ? root.detailDevice.connected : false

                        trailing: ActionButton {
                            visible: root.detailDevice !== null && !root.detailDevice.blocked
                            enabled: root.detailDevice !== null && !BluetoothService.busy
                            text: root.detailDevice && root.detailDevice.connected ? qsTr("Disconnect") : qsTr(
                                                                                         "Connect")
                            onClicked: {
                                if (!root.detailDevice)
                                    return;

                                if (root.detailDevice.connected)
                                    BluetoothService.disconnectDevice(root.detailDevice);
                                else
                                    BluetoothService.connectDevice(root.detailDevice);
                            }
                        }
                    }
                }

                SidebarSection {
                    Layout.topMargin: detailScroll.gapFor(2, 1)
                    visible: root.detailDevice !== null && (root.detailDevice.paired || root.detailDevice.bonded
                                                            || root.detailDevice.trusted)

                    SettingsRow {
                        Layout.fillWidth: true
                        iconName: "verified_user"
                        title: qsTr("Trust device")
                        trailing: StyledSwitch {
                            checked: root.detailDevice ? !!root.detailDevice.trusted : false
                            enabled: root.detailDevice !== null && !BluetoothService.busy
                            Accessible.name: qsTr("Trust %1").arg(root.detailDevice ? root.detailDevice.name :
                                                                                      "")
                            onToggled: {
                                if (root.detailDevice)
                                    BluetoothService.setDeviceTrusted(root.detailDevice, checked);
                            }
                        }
                    }

                    SettingsRow {
                        Layout.fillWidth: true
                        iconName: "power_settings_new"
                        title: qsTr("Wake computer")
                        trailing: StyledSwitch {
                            checked: root.detailDevice ? !!root.detailDevice.wakeAllowed : false
                            enabled: root.detailDevice !== null && !BluetoothService.busy
                            Accessible.name: qsTr("Allow %1 to wake the computer").arg(root.detailDevice
                                                                                       ? root.detailDevice.name :
                                                                                         "")
                            onToggled: {
                                if (root.detailDevice)
                                    BluetoothService.setDeviceWakeAllowed(root.detailDevice, checked);
                            }
                        }
                    }
                }

                SidebarSection {
                    Layout.topMargin: detailScroll.gapFor(3, 1)
                    visible: root.detailDevice !== null && !root.detailDevice.blocked

                    SettingsActionRow {
                        Layout.fillWidth: true
                        enabled: root.detailDevice !== null && !BluetoothService.busy
                        iconName: "delete"
                        text: qsTr("Forget device")
                        trailingIconName: ""
                        onClicked: {
                            root.pendingForgetDevice = root.detailDevice;
                            forgetDialog.open();
                        }
                    }
                }
            }
        }
    }

    MaterialDialog {
        id: forgetDialog

        width: Math.min(320, root.width - 48)
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        dialogTitle: qsTr("Forget Bluetooth device")
        messageText: root.pendingForgetDevice ? qsTr("This will delete the pairing information for “%1”.").arg(
                                                    root.pendingForgetDevice.name) : ""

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
                        root.pendingForgetDevice = null;
                    }
                }

                ActionButton {
                    text: qsTr("Forget")
                    onClicked: {
                        const target = root.pendingForgetDevice;
                        forgetDialog.close();
                        root.pendingForgetDevice = null;
                        if (target)
                            BluetoothService.forgetDevice(target);
                    }
                }
            }
        }
    }

    headerTools: RowLayout {
        visible: !root.detailOpen
        spacing: Appearance.spacing.xSmall

        IconButton {
            enabled: BluetoothService.available && BluetoothService.enabled && !BluetoothService.busy &&
                     !root.refreshLoading
            iconName: "refresh"
            iconSize: 21
            iconColor: Appearance.colors.colOnLayer2
            accessibleName: qsTr("Scan for Bluetooth devices again")
            hoverStateLayerColor: Appearance.colors.colLayer2Hover
            pressedStateLayerColor: Appearance.colors.colLayer2Active
            onClicked: root.restartDiscoveryLease()
        }

        StyledSwitch {
            scale: 0.8
            checked: BluetoothService.enabled
            enabled: BluetoothService.available && !BluetoothService.busy
            Accessible.name: qsTr("Bluetooth switch")
            onToggled: BluetoothService.setBluetoothEnabled(checked)
        }
    }

    component DeviceSection: ColumnLayout {
        id: deviceSection

        property string sectionTitle: ""
        property var devicesModel: []
        property string category: ""

        Layout.fillWidth: true
        spacing: Metrics.spacingS

        Text {
            Layout.fillWidth: true
            visible: deviceSection.sectionTitle.length > 0
            text: deviceSection.sectionTitle
            color: Appearance.colors.colOnSurface
            font.family: Typography.titleMedium.family
            font.pixelSize: Typography.titleMedium.pixelSize
            font.weight: Typography.titleMedium.weight
            elide: Text.ElideRight
        }

        Repeater {
            model: devicePages.items

            BluetoothDeviceRow {
                required property var modelData
                required property int index
                Layout.topMargin: sidebarScroll.gapFor(index, 0.16)

                Layout.fillWidth: true
                deviceData: modelData
                deviceCategory: deviceSection.category
            }
        }
        ListPagination {
            id: devicePages
            model: deviceSection.devicesModel
        }
    }

    component BluetoothDeviceRow: SettingsRow {
        id: deviceRow

        required property var deviceData
        property string deviceCategory: ""

        iconName: BluetoothDeviceIcon.iconName(deviceData)
        title: deviceData.name
        supportingText: root.deviceSupportingText(deviceData)
        highlighted: deviceData.connected
        enabled: !deviceData.blocked
        interactive: deviceRow.deviceCategory !== "available"
        onClicked: root.openDevice(deviceRow.deviceData)

        trailing: RowLayout {
            spacing: Appearance.spacing.xSmall

            MaterialSymbol {
                visible: deviceRow.deviceData.batteryAvailable
                text: deviceRow.deviceData.batteryLevel > 80 ? "battery_full" :
                                                               deviceRow.deviceData.batteryLevel > 30
                                                               ? "battery_4_bar" : "battery_1_bar"
                iconSize: 18
                color: Appearance.colors.colOnLayer1
            }

            ActionButton {
                visible: !deviceRow.deviceData.blocked
                enabled: !BluetoothService.busy
                text: deviceRow.deviceCategory === "connected" ? qsTr("Disconnect") :
                                                                 deviceRow.deviceCategory === "paired" ? qsTr(
                                                                                                             "Connect") :
                                                                                                         qsTr("Pair")
                filled: false
                onClicked: {
                    if (deviceRow.deviceCategory === "connected")
                        BluetoothService.disconnectDevice(deviceRow.deviceData);
                    else if (deviceRow.deviceCategory === "paired")
                        BluetoothService.connectDevice(deviceRow.deviceData);
                    else
                        BluetoothService.pairDevice(deviceRow.deviceData);
                }
            }

            IconButton {
                visible: deviceRow.deviceCategory !== "available"
                controlSize: 34
                enabled: !BluetoothService.busy
                iconName: "chevron_right"
                iconSize: 20
                iconColor: Appearance.colors.colOnLayer2
                accessibleName: qsTr("Bluetooth device action")
                hoverStateLayerColor: Appearance.colors.colLayer3Hover
                pressedStateLayerColor: Appearance.colors.colLayer3Active
                onClicked: root.openDevice(deviceRow.deviceData)
            }
        }
    }
}

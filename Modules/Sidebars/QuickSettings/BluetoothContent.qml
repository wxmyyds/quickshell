import QtQuick

import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import qs.Modules.ControlCenter

WidgetPanel {
    id: root

    property bool foreground: false
    readonly property bool isActive: root.foreground && WidgetState.quickSettingsView === "bluetooth"
    property bool discoveryLeaseAcquired: false
    property bool initialLoadAttempted: false
    property bool initialLoading: false
    property bool refreshLoading: false
    property var selectedDevice: null
    readonly property bool detailOpen: !!selectedDevice
    readonly property bool usable: BluetoothService.enabled && !BluetoothService.blocked
    readonly property bool canChange: usable && !BluetoothService.busy
    readonly property var savedDevices: BluetoothService.connectedDevices.concat(
                                            BluetoothService.pairedDevices)
    readonly property string stateMessage: {
        if (BluetoothService.lastError.length > 0)
            return BluetoothService.lastError;

        if (!BluetoothService.available)
            return qsTr("No Bluetooth adapter detected or BlueZ is unavailable");

        if (BluetoothService.blocked)
            return qsTranslate("ConnectedDevicesPage", "The Bluetooth adapter is blocked by rfkill");
        if (!root.usable)
            return qsTr("Bluetooth is off");

        return "";
    }

    function beginInitialLoad() {
        if (!root.isActive || !root.usable || root.initialLoadAttempted)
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
        if (!root.discoveryLeaseAcquired || !root.canChange || root.refreshLoading)
            return;

        finishInitialLoad();
        BluetoothService.releaseDiscovery("right-sidebar-bluetooth");
        BluetoothService.acquireDiscovery("right-sidebar-bluetooth");
        refreshLoading = true;
        refreshTimer.restart();
    }

    function toggleConnection(device) {
        if (!root.canChange || !device)
            return;
        if (device.connected)
            BluetoothService.disconnectDevice(device);
        else if (!device.blocked)
            BluetoothService.connectDevice(device);
    }
    function openDevice(device) {
        if (!device)
            return;
        detail.retained = device;
        root.selectedDevice = device;
    }

    function closeDetail() {
        root.selectedDevice = null;
    }

    title: root.detailOpen ? detail.item?.pageTitle || root.selectedDevice.name : qsTr("Bluetooth")
    icon: "bluetooth"
    showBackButton: true
    backAction: () => {
        if (root.detailOpen) {
            root.closeDetail();
            return;
        }
        return WidgetState.quickSettingsView = "settings";
    }
    onIsActiveChanged: {
        if (!root.isActive)
            root.closeDetail();
        updateDiscoveryLease();
    }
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
            if (!BluetoothService.enabled) {
                root.finishTransientLoading();
                root.closeDetail();
                root.initialLoadAttempted = false;
            } else if (root.isActive) {
                Qt.callLater(root.beginInitialLoad);
            }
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

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        PageTransitionLayer {
            anchors.fill: parent
            active: !root.detailOpen
            hubPage: true
            transitionsEnabled: root.foreground
            ColumnLayout {
                anchors.fill: parent
                spacing: Appearance.spacing.small

                SidebarFlickable {
                    id: sidebarScroll
                    refreshEnabled: root.isActive && root.canChange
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
                        CollapseArea {
                            expanded: root.stateMessage.length > 0
                            spacing: Metrics.spacingL
                            InlineStatusBanner {
                                Layout.topMargin: sidebarScroll.gapFor(0, 1)
                                Layout.fillWidth: true
                                tone: BluetoothService.lastError.length > 0 ? "error" : "info"
                                message: root.stateMessage
                            }
                        }

                        CollapseArea {
                            expanded: root.usable && root.savedDevices.length > 0
                            spacing: Metrics.spacingL
                            SidebarSection {
                                Layout.topMargin: sidebarScroll.gapFor(1, 1)
                                title: qsTranslate("ConnectedDevicesPage", "Paired devices")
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
                                        QuickBluetoothRow {
                                            panel: root
                                            required property var modelData
                                            required property int index
                                            device: modelData
                                            segmentCount: savedPages.items.length
                                            segmentIndex: index
                                        }
                                    }
                                }
                                ListPagination {
                                    id: savedPages
                                    onCurrentPageChanged: if (visible && root.foreground)
                                                              savedPagesFade.restart()
                                    model: root.savedDevices
                                }
                            }
                        }

                        CollapseArea {
                            expanded: root.usable
                            spacing: Metrics.spacingL
                            SettingsSection {
                                flat: true
                                Layout.fillWidth: true
                                Layout.topMargin: sidebarScroll.gapFor(2, 1)
                                title: qsTranslate("BluetoothPairingPage", "Nearby devices")

                                CollapseArea {
                                    expanded: root.initialLoading && BluetoothService.availableDevices.length
                                              === 0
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
                                                accessibleName: qsTr(
                                                                    "Searching for available Bluetooth devices")
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: qsTr("Searching for nearby devices")
                                                color: Appearance.colors.colOnLayer1
                                                font.family: Fonts.ui
                                                font.pixelSize: 12
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    id: availablePagesRows
                                    Layout.fillWidth: true
                                    spacing: Appearance.list.gap
                                    ContentFade {
                                        id: availablePagesFade
                                        target: availablePagesRows
                                    }
                                    Repeater {
                                        model: availablePages.items
                                        QuickBluetoothRow {
                                            panel: root
                                            required property var modelData
                                            required property int index
                                            segmentCount: availablePages.items.length
                                            segmentIndex: index
                                            device: modelData
                                        }
                                    }
                                }
                                ListPagination {
                                    id: availablePages
                                    onCurrentPageChanged: if (visible && root.foreground)
                                                              availablePagesFade.restart()
                                    model: BluetoothService.availableDevices
                                }

                                SettingsRow {
                                    iconContainer: false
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
                                Layout.topMargin: sidebarScroll.gapFor(3, 1)
                                title: qsTr("Adapters")
                                supportingText: BluetoothService.discovering ? qsTr(
                                                                                   "Searching for nearby devices") :
                                                                               qsTr("Device discovery is paused")

                                SettingsRow {
                                    iconContainer: false
                                    Layout.fillWidth: true
                                    visible: BluetoothService.available
                                    iconName: "visibility"
                                    title: qsTr("Allow discovery")
                                    supportingText: qsTranslate("ConnectedDevicesPage",
                                                                "Let other devices find this one")
                                    enabled: root.canChange
                                    trailing: StyledSwitch {
                                        checked: BluetoothService.discoverable
                                        Accessible.name: qsTr("Bluetooth discoverability")
                                        onToggled: BluetoothService.setDiscoverable(checked)
                                    }
                                }

                                SettingsRow {
                                    iconContainer: false
                                    Layout.fillWidth: true
                                    visible: BluetoothService.available
                                    iconName: "handshake"
                                    title: qsTr("Allow pairing")
                                    supportingText: qsTranslate("ConnectedDevicesPage",
                                                                "Accept pairing requests from other devices")
                                    enabled: root.canChange
                                    trailing: StyledSwitch {
                                        checked: BluetoothService.pairable
                                        Accessible.name: qsTr("Bluetooth pairing")
                                        onToggled: BluetoothService.setPairable(checked)
                                    }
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
        }
        PageTransitionLayer {
            id: detailLayer
            anchors.fill: parent
            active: root.detailOpen
            transitionsEnabled: root.foreground
            Loader {
                id: detail
                anchors.fill: parent
                active: detailLayer.active || detailLayer.opacity > 0
                property var retained: null
                onActiveChanged: if (!active)
                                     retained = null
                sourceComponent: BluetoothDevicePage {
                    deviceAddress: detail.retained?.address || ""
                    deviceAdapterId: detail.retained?.adapterId || ""
                    onReturnRequested: if (root.detailOpen)
                                           root.closeDetail()
                }
            }
        }
    }
    headerTools: RowLayout {
        enabled: !root.detailOpen
        opacity: root.detailOpen ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.animation.expressiveFastEffects.duration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
        }
        spacing: Appearance.spacing.xSmall

        IconButton {
            id: refreshButton
            enabled: root.canChange && !root.refreshLoading
            iconName: "refresh"
            iconSize: 21
            readonly property bool waiting: root.refreshLoading || (BluetoothService.busy &&
                                                                    !BluetoothService.devices.some(device
                                                                                                   => device.connecting
                                                                                                      || device.disconnecting
                                                                                                      || device.pairing))
            iconColor: waiting ? "transparent" : Appearance.colors.colOnLayer2
            accessibleName: qsTr("Scan for Bluetooth devices again")
            hoverStateLayerColor: Appearance.colors.colLayer2Hover
            pressedStateLayerColor: Appearance.colors.colLayer2Active
            onClicked: root.restartDiscoveryLease()
            InlineBusyIndicator {
                anchors.centerIn: parent
                busy: refreshButton.waiting
            }
        }

        StyledSwitch {
            scale: 0.8
            checked: root.usable
            enabled: BluetoothService.available && !BluetoothService.blocked && !BluetoothService.busy
            Accessible.name: qsTr("Bluetooth switch")
            onToggled: BluetoothService.setBluetoothEnabled(checked)
        }
    }
}

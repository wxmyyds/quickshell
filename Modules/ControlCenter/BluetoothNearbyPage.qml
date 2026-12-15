pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListGroup {
    id: root

    property bool presentationActive: false
    property string pendingAddress: ""
    property string pendingAdapter: ""
    readonly property bool scanning: presentationActive && BluetoothService.enabled &&
                                     !BluetoothService.blocked
    property bool leased: false
    signal paired

    function updateDiscoveryLease() {
        if (root.scanning && !root.leased) {
            BluetoothService.acquireDiscovery("control-center-bluetooth-pairing");
            root.leased = true;
        } else if (!root.scanning) {
            root.closeChildWindows();
        }
    }

    function closeChildWindows() {
        if (root.leased) {
            BluetoothService.releaseDiscovery("control-center-bluetooth-pairing");
            root.leased = false;
        }
    }

    onScanningChanged: root.updateDiscoveryLease()
    Component.onCompleted: root.updateDiscoveryLease()
    Component.onDestruction: root.closeChildWindows()

    Connections {
        target: BluetoothService
        function onOperationSucceeded(operation) {
            if (operation === "pair" && root.pendingAddress) {
                root.pendingAddress = "";
                root.paired();
            }
        }
        function onOperationFailed(operation, message) {
            if (operation === "pair")
                root.pendingAddress = "";
        }
    }

    SettingsRow {
        Layout.fillWidth: true
        visible: BluetoothService.availableDevices.length === 0
        iconName: BluetoothService.discovering ? "radar" : "devices_other"
        title: BluetoothService.discovering ? qsTranslate("BluetoothPairingPage",
                                                          "Searching for nearby devices") : qsTranslate(
                                                  "BluetoothPairingPage", "No nearby devices found yet")
        trailing: InlineBusyIndicator {
            busy: BluetoothService.discovering
        }
    }

    Repeater {
        model: BluetoothService.availableDevices
        BluetoothDeviceRow {
            device: modelData
            required property int index
            required property var modelData
            readonly property bool pairing: modelData.pairing || (root.pendingAddress === modelData.address
                                                                  && root.pendingAdapter
                                                                  === modelData.adapterId)
            segmentIndex: index
            segmentCount: BluetoothService.availableDevices.length
            busy: pairing
            enabled: root.scanning && !BluetoothService.busy && !modelData.blocked
            onClicked: {
                root.pendingAddress = modelData.address;
                root.pendingAdapter = modelData.adapterId;
                BluetoothService.pairDevice(modelData);
            }
        }
    }
}

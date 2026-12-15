import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    property string deviceAddress: ""
    property string deviceAdapterId: ""
    property bool pageReady: false
    readonly property var device: BluetoothService.devices.find(candidate => {
        return candidate.address === root.deviceAddress && (root.deviceAdapterId.length === 0
                                                            || candidate.adapterId === root.deviceAdapterId);
    }) || null
    readonly property string pageTitle: root.device ? root.device.name : qsTr("Bluetooth device")
    readonly property bool deviceChanging: !!root.device && (root.device.connecting || root.device.disconnecting
                                                             || root.device.pairing)

    signal returnRequested

    readonly property string deviceType: {
        switch (BluetoothDeviceIcon.iconName(root.device)) {
        case "headphones":
            return qsTr("Headphones");
        case "speaker":
            return qsTr("Audio");
        case "keyboard":
            return qsTr("Keyboard");
        case "mouse":
            return qsTr("Input");
        case "smartphone":
            return qsTr("Phone");
        case "computer":
            return qsTr("Computer");
        default:
            return qsTr("Unknown");
        }
    }

    function ensureDeviceAvailable() {
        if (root.pageReady && !root.device)
            root.returnRequested();
    }

    onDeviceChanged: root.ensureDeviceAvailable()
    Component.onCompleted: {
        root.pageReady = true;
        // The host connects returnRequested after the asynchronous Loader finishes.
        Qt.callLater(root.ensureDeviceAvailable);
    }

    Connections {
        function onEnabledChanged() {
            if (!BluetoothService.enabled)
                root.returnRequested();
        }

        function onOperationSucceeded(operation) {
            if (operation === "forget")
                root.returnRequested();
        }

        target: BluetoothService
    }

    banner: InlineStatusBanner {
        visible: BluetoothService.lastError.length > 0
        tone: "error"
        message: BluetoothService.lastError
    }
    SettingsListGroup {
        title: qsTr("Device")
        SettingsValue {
            title: qsTr("Address")
            value: root.device?.address || "—"
        }
        SettingsValue {
            title: qsTr("Type")
            value: root.deviceType
        }
        SettingsValue {
            title: qsTr("Battery")
            value: root.device?.batteryAvailable ? qsTr("%1%").arg(root.device.batteryLevel) : qsTr(
                                                       "Unavailable")

        }
        SettingsValue {
            title: qsTr("Adapter")
            value: root.device?.adapterId || "—"
        }
    }
    SettingsListGroup {
        title: qsTr("Connection", "Bluetooth settings section")
        enabled: root.device !== null && BluetoothService.enabled && !BluetoothService.busy
        SettingsToggle {
            title: qsTr("Connected")
            checked: !!root.device?.connected
            supportingText: root.device?.connecting ? qsTr("Connecting…") : root.device?.disconnecting ? qsTr(
                                                                                                             "Disconnecting…") :
                                                                                                         root.device
                                                                                                         ?.blocked
                                                                                                         ? qsTr("Blocked") :
                                                                                                           ""
            enabled: !root.deviceChanging && (!root.device?.blocked || checked)
            onToggled: value => {
                if (value)
                    BluetoothService.connectDevice(root.device);
                else
                    BluetoothService.disconnectDevice(root.device);
            }
        }
        SettingsToggle {
            title: qsTr("Trusted device")
            checked: !!root.device?.trusted
            onToggled: value => BluetoothService.setDeviceTrusted(root.device, value)
        }
        SettingsToggle {
            title: qsTr("Block device")
            checked: !!root.device?.blocked
            onToggled: value => BluetoothService.setDeviceBlocked(root.device, value)
        }
        SettingsToggle {
            title: qsTr("Allow wake")
            checked: !!root.device?.wakeAllowed
            onToggled: value => BluetoothService.setDeviceWakeAllowed(root.device, value)
        }
        SettingsRow {
            Layout.fillWidth: true
            iconName: "delete"
            title: qsTr("Forget device")
            interactive: true
            onClicked: forgetDialog.open()
        }
    }

    MaterialDialog {
        id: forgetDialog

        anchors.centerIn: Overlay.overlay
        width: Math.min(420, root.width - Metrics.spacingL * 2)
        dialogTitle: root.device ? qsTr("Forget “%1”?").arg(root.device.name) : qsTr("Forget device?")
        messageText: qsTr("This removes the saved Bluetooth pairing information for this device.")

        actionsComponent: Component {
            RowLayout {
                spacing: Metrics.spacingS

                Item {
                    Layout.fillWidth: true
                }

                ActionButton {
                    text: qsTr("Cancel")
                    onClicked: forgetDialog.close()
                }

                ActionButton {
                    enabled: root.device !== null && !BluetoothService.busy
                    text: qsTr("Forget")
                    onClicked: {
                        const target = root.device;
                        forgetDialog.close();
                        if (target)
                            BluetoothService.forgetDevice(target);
                    }
                }
            }
        }
    }
}

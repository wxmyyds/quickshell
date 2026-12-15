pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    readonly property string statusMessage: {
        if (BluetoothService.lastError.length > 0)
            return BluetoothService.lastError;

        if (!BluetoothService.available)
            return qsTr("No Bluetooth adapter detected or BlueZ is unavailable");

        if (BluetoothService.blocked)
            return qsTr("The Bluetooth adapter is blocked by rfkill");

        return "";
    }

    signal pairingRequested
    signal deviceRequested(string address, string adapterId)

    readonly property string pageTitle: qsTr("Bluetooth")
    property bool presentationActive: false

    function closeChildWindows() {
        nearby.closeChildWindows();
    }

    master: SettingMasterSwitch {
        id: masterSwitch
        title: qsTr("Bluetooth")
        checked: BluetoothService.enabled && !BluetoothService.blocked
        enabled: BluetoothService.available && !BluetoothService.blocked && !BluetoothService.busy
        onToggled: value => BluetoothService.setBluetoothEnabled(value)
    }

    banner: InlineStatusBanner {
        visible: root.statusMessage.length > 0
        tone: BluetoothService.lastError.length > 0 || !BluetoothService.available ? "error" : "warning"
        message: root.statusMessage
    }

    SettingsListGroup {
        id: connected
        title: qsTr("Connected devices")
        visible: BluetoothService.connectedDevices.length > 0
        Repeater {
            model: BluetoothService.connectedDevices
            delegate: deviceRow
        }
    }

    Component {
        id: deviceRow
        BluetoothDeviceRow {
            required property int index
            required property var modelData
            segmentIndex: index
            segmentCount: modelData.connected ? BluetoothService.connectedDevices.length :
                                                BluetoothService.pairedDevices.length
            device: modelData
            navigation: true
            onClicked: root.deviceRequested(modelData.address, modelData.adapterId)
        }
    }

    SettingsListGroup {
        id: permissions
        SettingsSearchAnchor {
            target: root.contentEnabled ? permissions : masterSwitch
            declaration:
                '{"id":"general.connected-devices.section.advanced-settings","route":"general.connected-devices","title":"Advanced settings","context":"ConnectedDevicesPage","icon":"devices_other","aliases":[]}'
        }
        SettingsToggle {
            title: qsTr("Allow discovery")
            supportingText: qsTr("Let other devices find this one")
            checked: BluetoothService.discoverable
            enabled: !BluetoothService.busy
            onToggled: value => BluetoothService.setDiscoverable(value)
        }
        SettingsToggle {
            title: qsTr("Allow pairing")
            supportingText: qsTr("Accept pairing requests from other devices")
            checked: BluetoothService.pairable
            enabled: !BluetoothService.busy
            onToggled: value => BluetoothService.setPairable(value)
        }
    }

    SettingsListGroup {
        id: saved
        visible: BluetoothService.pairedDevices.length > 0 || !BluetoothService.connected
        title: qsTr("Paired devices")
        SettingsSearchAnchor {
            target: !root.contentEnabled ? masterSwitch : BluetoothService.connected ? connected : saved
            declaration:
                '{"id":"general.connected-devices.section.saved-devices","route":"general.connected-devices","title":"Saved devices","context":"ConnectedDevicesPage","icon":"devices_other","aliases":[]}'
        }
        Repeater {
            model: BluetoothService.pairedDevices
            delegate: deviceRow
        }
        SettingsRow {
            Layout.fillWidth: true
            visible: !BluetoothService.connected && BluetoothService.pairedDevices.length === 0
            iconName: "devices_other"
            title: qsTr("No saved devices")
        }
    }

    BluetoothNearbyPage {
        id: nearby
        title: qsTranslate("BluetoothPairingPage", "Nearby devices")
        presentationActive: root.presentationActive && root.contentEnabled
    }

    SettingsListGroup {
        id: adapters
        visible: BluetoothService.adapters.length > 1
        title: qsTr("Bluetooth adapter")
        SettingsSearchAnchor {
            target: root.contentEnabled && BluetoothService.adapters.length > 1 ? adapters : masterSwitch
            declaration:
                '{"id":"general.connected-devices.section.bluetooth-adapter","route":"general.connected-devices","title":"Bluetooth adapter","context":"ConnectedDevicesPage","icon":"devices_other","aliases":[]}'
        }
        Repeater {
            model: BluetoothService.adapters
            SettingsToggle {
                required property int index
                required property var modelData
                segmentIndex: index
                segmentCount: BluetoothService.adapters.length
                iconName: modelData.blocked ? "bluetooth_disabled" : "settings_bluetooth"
                title: modelData.name || modelData.id || qsTr("Bluetooth adapter")
                supportingText: modelData.blocked ? qsTr("%1 · Blocked by rfkill").arg(modelData.id) :
                                                    modelData.id
                checked: modelData.enabled
                enabled: !modelData.blocked && !BluetoothService.busy
                onToggled: value => BluetoothService.setAdapterEnabled(modelData, value)
            }
        }
    }
}

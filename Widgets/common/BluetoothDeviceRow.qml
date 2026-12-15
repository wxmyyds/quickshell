import QtQuick
import qs.Common

DeviceRow {
    id: root

    required property var device
    readonly property bool nearby: !!device && !device.connected && !device.paired && !device.bonded &&
                                   !device.trusted
    readonly property string deviceType: {
        switch (iconName) {
        case "headphones":
        case "speaker":
            return qsTranslate("BluetoothDevicePage", "Audio");
        case "keyboard":
            return qsTranslate("BluetoothDevicePage", "Keyboard");
        case "mouse":
            return qsTranslate("BluetoothDevicePage", "Input");
        case "smartphone":
            return qsTranslate("BluetoothDevicePage", "Phone");
        case "computer":
            return qsTranslate("BluetoothDevicePage", "Computer");
        default:
            return "";
        }
    }
    busy: !!device && (device.connecting || device.disconnecting || device.pairing)
    iconName: BluetoothDeviceIcon.iconName(device)
    iconColor: device?.connected ? Appearance.colors.colPrimary : Appearance.colors.colOnSurfaceVariant
    title: device?.name || ""
    supportingText: {
        if (!device)
            return "";
        if (device.blocked)
            return qsTranslate("ConnectedDevicesPage", "Blocked");
        if (device.pairing)
            return qsTranslate("BluetoothPairingPage", "Pairing…");
        if (device.connecting)
            return qsTranslate("BluetoothDevicePage", "Connecting…");
        if (device.disconnecting)
            return qsTranslate("BluetoothDevicePage", "Disconnecting…");
        const status = nearby ? "" : device.connected ? qsTranslate("ConnectedDevicesPage", "Connected") : qsTranslate(
                                                            "ConnectedDevicesPage", "Not connected");
        const battery = device.batteryAvailable ? qsTranslate("BluetoothContent", "Battery %1%").arg(
                                                      device.batteryLevel) : "";
        return [status, deviceType, battery].filter(Boolean).join(" · ") || device.address;
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

BluetoothDeviceRow {
    id: row
    required property Item panel
    enabled: row.panel.usable && (!nearby || (!device.blocked && row.panel.canChange))
    onClicked: nearby ? BluetoothService.pairDevice(device) : row.panel.openDevice(device)

    trailing: RowLayout {
        spacing: Appearance.spacing.xSmall
        ActionButton {
            visible: !row.device.blocked || row.device.connected
            enabled: row.panel.canChange
            text: row.nearby ? qsTranslate("BluetoothContent", "Pair") : row.device.connected ? qsTranslate("BluetoothContent",
                                                                                                            "Disconnect") :
                                                                                                qsTranslate(
                                                                                                    "BluetoothContent",
                                                                                                    "Connect")
            onClicked: row.nearby ? BluetoothService.pairDevice(row.device) : row.panel.toggleConnection(
                                        row.device)
        }
        IconButton {
            visible: !row.nearby && row.interactive
            controlSize: 34
            iconName: "chevron_right"
            iconSize: Appearance.list.trailingIconSize
            iconColor: Appearance.colors.colOnSurfaceVariant
            accessibleName: qsTranslate("BluetoothContent", "Bluetooth device action")
            onClicked: row.panel.openDevice(row.device)
        }
    }
}

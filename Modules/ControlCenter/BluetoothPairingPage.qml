import QtQuick
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    property bool presentationActive: false
    signal returnRequested

    function closeChildWindows() {
        nearby.closeChildWindows();
    }

    Connections {
        target: BluetoothService
        function onEnabledChanged() {
            if (!BluetoothService.enabled)
                root.returnRequested();
        }
    }

    banner: InlineStatusBanner {
        visible: message.length > 0
        tone: "error"
        message: BluetoothService.lastError || (!BluetoothService.enabled ? qsTr("Bluetooth is off") : "")
    }

    BluetoothNearbyPage {
        id: nearby
        title: searchAnchor0.title
        presentationActive: root.presentationActive
        onPaired: root.returnRequested()
        SettingsSearchAnchor {
            id: searchAnchor0
            target: nearby
            declaration:
                '{"id":"general.bluetooth-pairing.section.nearby-devices","route":"general.bluetooth-pairing","title":"Nearby devices","context":"BluetoothPairingPage","icon":"bluetooth_searching","aliases":[]}'
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Clavis.Runtime
import qs.Services
import qs.Widgets.common

SettingsListGroup {
    id: root
    title: qsTranslate("SettingsCategoryPage", "Wired devices")
    WiredDevices {
        id: usb
        active: root.visible && ControlCenterService.visible
    }
    SettingsRow {
        Layout.fillWidth: true
        visible: usb.devices.length === 0
        title: usb.error ? qsTr("Could not read wired devices") : qsTr("No wired devices connected")
        supportingText: usb.error
        iconName: usb.error ? "error" : "usb"
    }
    Repeater {
        model: usb.devices
        delegate: SettingsRow {
            required property int index
            required property var modelData
            Layout.fillWidth: true
            segmentIndex: index
            segmentCount: usb.devices.length
            title: modelData.name
            supportingText: modelData.vendor
            iconName: modelData.icon
        }
    }
}

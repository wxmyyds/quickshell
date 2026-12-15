pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListPage {
    master: SettingMasterSwitch {
        id: dnd
        title: qsTr("Do not disturb")
        checked: UiPreferences.dndEnabled
        onToggled: value => UiPreferences.setDndEnabled(value)
    }
    SettingsSearchAnchor {
        target: dnd
        declaration:
            '{"id":"notifications.dnd","route":"notifications","title":"Do not disturb","context":"NotificationSettingsPage","icon":"do_not_disturb_on","aliases":["DND"]}'
    }
    SettingsListGroup {
        title: qsTr("General")
        Repeater {
            model: [qsTr("Show on lock screen"), qsTr("Show avatar banner"), qsTr("Notification history")]
            delegate: SettingsToggle {
                required property string modelData
                title: modelData
                enabled: false
                supportingText: qsTr("Currently unavailable")
            }
        }
        SettingsSlider {
            title: qsTr("Popup timeout (seconds)")
            supportingText: qsTr(
                                "Used when notifications are allowed and the app does not specify a timeout.")
            from: 1
            to: 15
            stepSize: 1
            value: UiPreferences.notificationTimeoutMs / 1000
            onCommitted: value => UiPreferences.setNotificationTimeout(value * 1000)
        }
    }
}

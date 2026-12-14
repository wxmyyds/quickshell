pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

ColumnLayout {
    id: root
    spacing: 0
    readonly property Item searchLeaf: master.checked ? scroll : master
    SettingMasterSwitch {
        id: master
        Layout.fillWidth: true
        Layout.maximumWidth: 640
        Layout.leftMargin: Metrics.pageMargin
        Layout.rightMargin: Metrics.pageMargin
        Layout.alignment: Qt.AlignHCenter
        title: qsTr("Do not disturb")
        checked: UiPreferences.dndEnabled
        onToggled: value => UiPreferences.setDndEnabled(value)
    }
    StyledFlickable {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: controls.implicitHeight + Metrics.pageMargin * 2
        SettingsSection {
            id: controls
            visible: master.checked
            y: Metrics.pageMargin
            anchors.horizontalCenter: parent.horizontalCenter
            width: master.width
            title: qsTr("General")
            contentSpacing: Appearance.list.gap
            SettingsSearchAnchor {
                target: master
                declaration:
                    '{"id":"notifications.dnd","route":"notifications","title":"Do not disturb","context":"NotificationSettingsPage","icon":"do_not_disturb_on","aliases":["DND"]}'
            }
            Repeater {
                model: [qsTr("Show on lock screen"), qsTr("Show avatar banner"), qsTr("Notification history")]
                delegate: SettingsRow {
                    required property string modelData
                    Layout.fillWidth: true
                    title: modelData
                    supportingText: qsTr("Currently unavailable")
                    enabled: false
                    opacity: 0.38
                }
            }
            GeneralSliderSetting {
                Layout.fillWidth: true
                title: qsTr("Popup timeout (seconds)")
                description: qsTr(
                                 "Used when notifications are allowed and the app does not specify a timeout.")
                from: 1
                to: 15
                stepSize: 1
                value: UiPreferences.notificationTimeoutMs / 1000
                onMoved: value => UiPreferences.setNotificationTimeout(value * 1000)
            }
        }
    }
}

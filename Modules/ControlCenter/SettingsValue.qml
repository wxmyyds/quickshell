pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Widgets.common

SettingsRow {
    id: root

    property string value: ""

    Layout.fillWidth: true
    supportingText: root.value
    expandSupportingText: true
}

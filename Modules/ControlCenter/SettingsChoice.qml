pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

SettingsRow {
    id: root
    Layout.fillWidth: true
    opacity: enabled ? 1 : 0.38
    property alias options: menu.options
    property alias value: menu.value
    property alias placeholder: menu.placeholder
    property alias valueRole: menu.valueRole
    property alias leadingDelegate: menu.leadingDelegate
    function closeMenu() {
        menu.closeMenu();
    }
    signal accepted(string value)
    trailing: SearchSelectMenuField {
        id: menu
        Accessible.name: root.title
        fieldHeight: 36
        Layout.maximumWidth: root.width * 0.53
        closeOnAccept: true
        onAccepted: value => root.accepted(value)
    }
}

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
    property bool checked: false
    signal toggled(bool value)
    interactive: enabled
    onClicked: root.toggled(!root.checked)
    trailing: StyledSwitch {
        checked: root.checked
        Accessible.name: root.title
        onToggled: root.toggled(checked)
    }
}

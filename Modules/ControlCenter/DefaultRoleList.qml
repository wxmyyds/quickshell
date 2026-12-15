pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListGroup {
    id: root
    required property var roles
    signal selected(string roleId)
    Repeater {
        model: root.roles
        delegate: SettingsLink {
            required property var modelData
            readonly property var role: DefaultApplicationsService.stateFor(modelData.id)
            title: modelData.title
            iconName: modelData.icon
            stateText: role.candidates?.find(option => option.value === role.currentId)?.label || ""
            onClicked: root.selected(modelData.id)
        }
    }
}

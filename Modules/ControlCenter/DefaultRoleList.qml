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
    visible: root.roles.length > 0
    Column {
        id: rows
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        spacing: Appearance.list.gap
        width: parent.width
        Repeater {
            model: root.roles
            delegate: SettingsChoice {
                required property var modelData
                required property int index
                width: parent.width
                segmentIndex: index
                segmentCount: root.roles.length
                readonly property var role: DefaultApplicationsService.stateFor(modelData.id)
                title: modelData.title
                iconName: modelData.icon
                placeholder: DefaultApplicationsService.loading ? qsTranslate("DefaultAppsPage", "Loading…") :
                                                                  modelData.id === "terminal" ? qsTranslate(
                                                                                                    "DefaultAppsPage",
                                                                                                    "System default") :
                                                                                                qsTranslate(
                                                                                                    "DefaultAppsPage",
                                                                                                    "No available applications")
                enabled: !DefaultApplicationsService.loading && !DefaultApplicationsService.busy
                         && options.length > 0
                options: role.candidates || []
                value: role.currentId || ""
                onAccepted: value => DefaultApplicationsService.setRole(modelData.id, value)
            }
        }
    }
}

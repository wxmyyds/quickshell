pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListPage {
    id: root
    required property string roleId
    readonly property var role: DefaultApplicationsService.stateFor(roleId)
    readonly property var definition: DefaultApplicationsService.definitionFor(roleId)
    SettingsListGroup {
        SettingsChoice {
            title: root.definition?.title || ""
            iconName: root.definition?.icon || ""
            placeholder: DefaultApplicationsService.loading ? qsTranslate("DefaultAppsPage", "Loading…") :
                                                              root.roleId === "terminal" ? qsTranslate(
                                                                                               "DefaultAppsPage",
                                                                                               "System default") :
                                                                                           qsTranslate(
                                                                                               "DefaultAppsPage",
                                                                                               "No available applications")
            enabled: !DefaultApplicationsService.loading && !DefaultApplicationsService.busy
                     && options.length > 0
            options: root.role.candidates || []
            value: root.role.currentId || ""
            onAccepted: value => DefaultApplicationsService.setRole(root.roleId, value)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListPage {
    Component.onCompleted: if (!DefaultApplicationsService.busy && !DefaultApplicationsService.loading)
                               DefaultApplicationsService.refresh()
    banner: DefaultAppsStatus {}
    DefaultRoleList {
        id: group0
        title: SpotlightCatalog.title("general.default-apps.section.internet")
        roles: DefaultApplicationsService.roleDefinitions.filter(r => r.group === "internet")
        SettingsSearchAnchor {
            target: group0
            declaration:
                '{"id":"general.default-apps.section.internet","route":"general.default-apps","title":"Internet","context":"DefaultAppsPage","icon":"settings","aliases":[]}'
        }
    }
    DefaultRoleList {
        id: group1
        title: SpotlightCatalog.title("general.default-apps.section.utilities")
        roles: DefaultApplicationsService.roleDefinitions.filter(r => r.group === "utilities")
        SettingsSearchAnchor {
            target: group1
            declaration:
                '{"id":"general.default-apps.section.utilities","route":"general.default-apps","title":"Utilities","context":"DefaultAppsPage","icon":"settings","aliases":[]}'
        }
    }
    DefaultRoleList {
        id: group2
        title: SpotlightCatalog.title("general.default-apps.section.documents")
        roles: DefaultApplicationsService.roleDefinitions.filter(r => r.group === "documents")
        SettingsSearchAnchor {
            target: group2
            declaration:
                '{"id":"general.default-apps.section.documents","route":"general.default-apps","title":"Documents","context":"DefaultAppsPage","icon":"settings","aliases":[]}'
        }
    }
    DefaultRoleList {
        id: group3
        title: SpotlightCatalog.title("general.default-apps.section.multimedia")
        roles: DefaultApplicationsService.roleDefinitions.filter(r => r.group === "multimedia")
        SettingsSearchAnchor {
            target: group3
            declaration:
                '{"id":"general.default-apps.section.multimedia","route":"general.default-apps","title":"Multimedia","context":"DefaultAppsPage","icon":"settings","aliases":[]}'
        }
    }
}

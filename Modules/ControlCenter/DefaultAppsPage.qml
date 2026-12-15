pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

Item {
    id: root
    property string roleId: ""
    property string displayedRole: ""
    onRoleIdChanged: if (roleId)
                         displayedRole = roleId
    readonly property string subpageTitle: roleId ? DefaultApplicationsService.definitionFor(roleId)?.title
                                                    || "" : ""
    readonly property Item searchLeaf: roleId && editor.item ? editor.item.searchLeaf : overview.searchLeaf
    function goBack() {
        if (!roleId)
            return false;
        roleId = "";
        return true;
    }
    function openSearchPath(path, serial) {
        goBack();
        return "ready";
    }
    Component.onCompleted: if (!DefaultApplicationsService.busy && !DefaultApplicationsService.loading)
                               DefaultApplicationsService.refresh()
    ColumnLayout {
        anchors.fill: parent
        DefaultAppsStatus {}
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            SettingsListPage {
                id: overview
                anchors.fill: parent
                active: !root.roleId
                hubPage: true
                DefaultRoleList {
                    id: group0
                    title: SpotlightCatalog.title("general.default-apps.section.internet")
                    roles: DefaultApplicationsService.roleDefinitions.filter(r => r.group === "internet")
                    onSelected: id => root.roleId = id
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
                    onSelected: id => root.roleId = id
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
                    onSelected: id => root.roleId = id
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
                    onSelected: id => root.roleId = id
                    SettingsSearchAnchor {
                        target: group3
                        declaration:
                            '{"id":"general.default-apps.section.multimedia","route":"general.default-apps","title":"Multimedia","context":"DefaultAppsPage","icon":"settings","aliases":[]}'
                    }
                }
            }
            PageTransitionLayer {
                id: roleLayer
                anchors.fill: parent
                active: !!root.roleId
                Loader {
                    id: editor
                    anchors.fill: parent
                    active: roleLayer.active || roleLayer.opacity > 0
                    sourceComponent: DefaultRoleEditor {
                        roleId: root.displayedRole
                    }
                }
            }
        }
    }
}

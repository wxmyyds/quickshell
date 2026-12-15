pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListPage {
    id: root
    signal navigateRequested(string pageId)
    SettingsListGroup {
        id: group0
        title: SpotlightCatalog.title("general.section.interface")
        SettingsSearchAnchor {
            target: group0
            declaration:
                '{"id":"general.section.interface","route":"general","title":"Interface","context":"GeneralOverviewPage","icon":"settings","aliases":[],"source":"GeneralOverviewPage.qml"}'
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.bar")
            iconName: SpotlightCatalog.route("general.bar").icon
            onClicked: root.navigateRequested("general.bar")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.dock")
            iconName: SpotlightCatalog.route("general.dock").icon
            onClicked: root.navigateRequested("general.dock")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.sidebar")
            iconName: SpotlightCatalog.route("general.sidebar").icon
            onClicked: root.navigateRequested("general.sidebar")
        }
        SettingsLink {
            title: SpotlightCatalog.title("desktop-layout")
            iconName: SpotlightCatalog.route("desktop-layout").icon
            onClicked: root.navigateRequested("desktop-layout")
        }
        SettingsLink {
            title: SpotlightCatalog.title("display")
            iconName: SpotlightCatalog.route("display").icon
            onClicked: root.navigateRequested("display")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.effects")
            iconName: SpotlightCatalog.route("general.effects").icon
            onClicked: root.navigateRequested("general.effects")
        }
    }
    SettingsListGroup {
        id: group1
        title: SpotlightCatalog.title("general.section.system")
        SettingsSearchAnchor {
            target: group1
            declaration:
                '{"id":"general.section.system","route":"general","title":"System","context":"GeneralOverviewPage","icon":"settings","aliases":[],"source":"GeneralOverviewPage.qml"}'
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.language-region")
            iconName: SpotlightCatalog.route("general.language-region").icon
            onClicked: root.navigateRequested("general.language-region")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.shortcuts")
            iconName: SpotlightCatalog.route("general.shortcuts").icon
            onClicked: root.navigateRequested("general.shortcuts")
        }
        SettingsLink {
            title: SpotlightCatalog.title("network-internet")
            iconName: SpotlightCatalog.route("network-internet").icon
            onClicked: root.navigateRequested("network-internet")
        }
        SettingsLink {
            title: SpotlightCatalog.title("devices")
            iconName: SpotlightCatalog.route("devices").icon
            onClicked: root.navigateRequested("devices")
        }
        SettingsLink {
            title: SpotlightCatalog.title("security")
            iconName: SpotlightCatalog.route("security").icon
            onClicked: root.navigateRequested("security")
        }
    }
    SettingsListGroup {
        id: group2
        title: SpotlightCatalog.title("general.section.applications")
        SettingsSearchAnchor {
            target: group2
            declaration:
                '{"id":"general.section.applications","route":"general","title":"Applications","context":"GeneralOverviewPage","icon":"settings","aliases":[],"source":"GeneralOverviewPage.qml"}'
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.default-apps")
            iconName: SpotlightCatalog.route("general.default-apps").icon
            onClicked: root.navigateRequested("general.default-apps")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.autostart")
            iconName: SpotlightCatalog.route("general.autostart").icon
            onClicked: root.navigateRequested("general.autostart")
        }
        SettingsLink {
            title: SpotlightCatalog.title("general.spotlight")
            iconName: SpotlightCatalog.route("general.spotlight").icon
            onClicked: root.navigateRequested("general.spotlight")
        }
    }
}

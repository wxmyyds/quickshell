pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

Item {
    id: root
    required property string category
    property string roleId: ""
    property string displayedRole: ""
    onRoleIdChanged: if (roleId)
                         displayedRole = roleId
    signal navigateRequested(string pageId)
    readonly property string subpageTitle: roleId ? DefaultApplicationsService.definitionFor(roleId)?.title
                                                    || "" : ""
    readonly property Item searchLeaf: roleId && editor.item ? editor.item.searchLeaf : list.searchLeaf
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
    Component.onCompleted: if (category === "apps" && !DefaultApplicationsService.loading &&
                                   !DefaultApplicationsService.busy)
                               DefaultApplicationsService.refresh()
    // Keep layout and translated labels independent of changing hardware state.
    readonly property var groups: {
        switch (category) {
        case "network-internet":
            return [
                        {
                            title: qsTr("Internet"),
                            rows: [
                                {
                                    route: "general.network",
                                    title: qsTr("Wi-Fi")
                                },
                                {
                                    route: "wired"
                                },
                                {
                                    title: qsTr("Private DNS")
                                },
                                {
                                    title: qsTr("Always-on VPN")
                                }
                            ]
                        },
                        {
                            title: qsTr("Data usage"),
                            rows: [
                                {
                                    title: qsTr("Metered network")
                                },
                                {
                                    title: qsTr("Auto-connect")
                                }
                            ]
                        },
                        {
                            title: qsTr("Hotspot & tethering"),
                            rows: [
                                {
                                    title: qsTr("Hotspot"),
                                    icon: "wifi_tethering"
                                }
                            ]
                        }
                    ];
        case "devices":
            return [
                        {
                            title: "",
                            rows: [
                                {
                                    route: "general.connected-devices",
                                    title: qsTr("Bluetooth"),
                                    icon: "bluetooth"
                                }
                            ]
                        },
                        {
                            title: qsTr("Wired devices"),
                            rows: [
                                {
                                    title: qsTr("Keyboards, mice and controllers"),
                                    icon: "usb"
                                }
                            ]
                        }
                    ];
        case "apps":
            return [
                        {
                            title: qsTr("Default apps"),
                            rows: DefaultApplicationsService.roleDefinitions,
                            defaults: true
                        },
                        {
                            title: qsTr("Startup"),
                            rows: [
                                {
                                    route: "general.autostart"
                                }
                            ]
                        },
                        {
                            title: qsTr("Spotlight"),
                            rows: [
                                {
                                    route: "general.spotlight"
                                }
                            ]
                        }
                    ];
        case "display":
            return [
                        {
                            title: qsTr("Display"),
                            rows: [
                                {
                                    route: "general.displays.configuration",
                                    description: qsTr(
                                                     "Resolution, refresh rate, scale, rotation and reflection")
                                },
                                {
                                    title: qsTr("Fractional scaling")
                                },
                                {
                                    title: qsTr("Reflection")
                                }
                            ]
                        },
                        {
                            title: qsTr("Eye comfort"),
                            rows: [
                                {
                                    route: "general.displays.gamma"
                                },
                                {
                                    route: "eye-comfort"
                                }
                            ]
                        },
                        {
                            title: qsTr("Personalization"),
                            personalization: true,
                            rows: [
                                {
                                    route: "wallpaper"
                                },
                                {
                                    route: "theme"
                                },
                                {
                                    route: "keystone"
                                }
                            ]
                        },
                        {
                            title: qsTr("Effects"),
                            rows: [
                                {
                                    route: "general.effects"
                                }
                            ]
                        }
                    ];
        case "system":
            return [
                        {
                            title: qsTr("General"),
                            rows: [
                                {
                                    route: "general.language-region"
                                },
                                {
                                    route: "general.shortcuts"
                                }
                            ]
                        },
                        {
                            title: qsTr("Interface"),
                            rows: [
                                {
                                    route: "general.bar"
                                },
                                {
                                    route: "general.dock"
                                },
                                {
                                    route: "general.sidebar"
                                },
                                {
                                    route: "desktop-layout"
                                }
                            ]
                        },
                        {
                            title: qsTr("More"),
                            rows: [
                                {
                                    route: "advanced"
                                }
                            ]
                        }
                    ];
        case "accounts":
            return [
                        {
                            title: qsTr("Accounts"),
                            rows: [
                                {
                                    route: "account"
                                }
                            ]
                        },
                        {
                            title: qsTr("Backup"),
                            rows: [
                                {
                                    route: "cloud"
                                },
                                {
                                    route: "backup"
                                }
                            ]
                        }
                    ];
        default:
            return [];
        }
    }

    function detail(id) {
        switch (id) {
        case "general.network":
            return NetworkService.activeWifi?.ssid || "";
        case "wired":
            return NetworkService.wiredConnected ? qsTr("Connected") : qsTr("Disconnected");
        case "general.connected-devices":
            return BluetoothService.connectedName || "";
        default:
            return "";
        }
    }
    ColumnLayout {
        anchors.fill: parent
        Loader {
            Layout.fillWidth: true
            active: root.category === "apps"
            visible: active && !!item?.visible
            sourceComponent: DefaultAppsStatus {}
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            SettingsListPage {
                id: list
                anchors.fill: parent
                active: !root.roleId
                hubPage: true
                Repeater {
                    model: root.groups
                    delegate: Loader {
                        id: group
                        required property var modelData
                        Layout.fillWidth: true
                        sourceComponent: modelData.defaults ? defaultsGroup : navigationGroup
                        Component {
                            id: defaultsGroup
                            DefaultRoleList {
                                roles: group.modelData.rows
                                title: group.modelData.title
                                onSelected: id => root.roleId = id
                            }
                        }
                        Component {
                            id: navigationGroup
                            SettingsListGroup {
                                title: group.modelData.title === SpotlightCatalog.title(root.category) ? "" :
                                                                                                         group.modelData.title

                                Repeater {
                                    model: group.modelData.rows
                                    delegate: SettingsLink {
                                        required property var modelData
                                        readonly property var entry: modelData.route
                                                                     ? SpotlightCatalog.setting(
                                                                           modelData.route) : null
                                        title: modelData.title || entry?.title || ""
                                        iconName: modelData.icon || entry?.icon || ""
                                        supportingText: modelData.description || ""
                                        enabled: !!entry && SpotlightCatalog.available(entry)
                                        stateText: enabled ? root.detail(modelData.route) : qsTr(
                                                                 "Currently unavailable")
                                        onClicked: root.navigateRequested(modelData.route)
                                    }
                                }
                                Loader {
                                    Layout.fillWidth: true
                                    active: !!group.modelData.personalization
                                    visible: active
                                    sourceComponent: SettingsChoice {
                                        id: lockStyle
                                        SettingsSearchAnchor {
                                            target: lockStyle
                                            declaration:
                                                '{"id":"theme.section.lock-screen","route":"display","title":"Lock screen style","context":"ThemePage","icon":"palette","aliases":[]}'
                                        }

                                        title: qsTranslate("ThemePage", "Lock screen style")
                                        options: PersonalizationConfig.lockScreenStyles.map(style => ({
                                            value: style.value,
                                            label: style.value === "default" ? qsTranslate("ThemePage",
                                                                                           "Default") :
                                                                               style.value === "caelestia"
                                                                               ? "Caelestia" : style.label
                                        }))
                                        value: PersonalizationConfig.lockScreenStyle
                                        onAccepted: value => PersonalizationConfig.setLockScreenStyle(value)
                                    }
                                }
                            }
                        }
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

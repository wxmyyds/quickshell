pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

StyledFlickable {
    id: root
    required property string category
    signal navigateRequested(string pageId)

    function defaultApp(role) {
        return {
            roleId: role.id,
            title: role.title,
            icon: role.icon
        };
    }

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
                            rows: DefaultApplicationsService.roleDefinitions.map(root.defaultApp)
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
                                    route: "general.displays.configuration"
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
                            title: qsTr("Theme"),
                            rows: [
                                {
                                    route: "templates"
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
                                    route: "account.section.cloud-storage",
                                    title: qsTr("Computer backup"),
                                    icon: "backup"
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
            return NetworkService.activeWifi?.ssid || (NetworkService.wifiEnabled ? qsTr("On") : qsTr("Off"));
        case "wired":
            return NetworkService.wiredConnected ? qsTr("Connected") : qsTr("Disconnected");
        case "general.connected-devices":
            return BluetoothService.connectedName || (BluetoothService.enabled ? qsTr("On") : qsTr("Off"));
        default:
            return "";
        }
    }
    Component.onCompleted: {
        if (category === "apps" && !DefaultApplicationsService.loading && !DefaultApplicationsService.busy)
            DefaultApplicationsService.refresh();
    }
    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + Metrics.pageMargin * 2
    ColumnLayout {
        id: column
        y: Metrics.pageMargin
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Metrics.spacingL
        Loader {
            Layout.fillWidth: true
            active: root.category === "apps"
            visible: active && !!item && item.message.length > 0
            sourceComponent: InlineStatusBanner {
                visible: message.length > 0
                tone: DefaultApplicationsService.lastError ? "error" : "info"
                message: DefaultApplicationsService.lastError || (DefaultApplicationsService.loading
                                                                  ? qsTranslate("DefaultAppsPage",
                                                                                "Reading system default applications…") :
                                                                    DefaultApplicationsService.lastMessage)
            }
        }
        Repeater {
            model: root.groups
            delegate: SettingsSection {
                id: group
                required property var modelData
                Layout.fillWidth: true
                title: modelData.title
                contentSpacing: Appearance.list.gap
                Repeater {
                    model: group.modelData.rows
                    delegate: SettingsRow {
                        id: row
                        required property var modelData
                        readonly property string route: modelData.route || ""
                        readonly property string roleId: modelData.roleId || ""
                        readonly property var entry: route ? SpotlightCatalog.setting(route) : null
                        readonly property var stateInfo: roleId ? DefaultApplicationsService.stateFor(roleId) :
                                                                  null
                        readonly property bool selectable: !!stateInfo?.candidates?.length
                        Layout.fillWidth: true
                        iconName: modelData.icon || entry?.icon || ""
                        title: modelData.title || entry?.title || ""
                        supportingText: roleId ? (selectable || DefaultApplicationsService.loading ? "" :
                                                                                                     qsTranslate(
                                                                                                         "DefaultAppsPage",
                                                                                                         "No available applications")) :
                                                 enabled ? root.detail(route) : qsTr("Currently unavailable")
                        interactive: route !== ""
                        enabled: roleId ? selectable && !DefaultApplicationsService.loading &&
                                          !DefaultApplicationsService.busy : !!entry
                                          && SpotlightCatalog.available(entry)
                        opacity: enabled ? 1 : 0.38
                        activeFocusOnTab: enabled && interactive
                        Accessible.name: title
                        Accessible.role: interactive ? Accessible.Button : Accessible.StaticText
                        Accessible.onPressAction: if (interactive && enabled)
                                                      clicked()
                        Keys.onReturnPressed: if (interactive)
                                                  clicked()
                        Keys.onSpacePressed: if (interactive)
                                                 clicked()
                        onClicked: {
                            if (!enabled || !entry)
                                return;
                            if (entry.anchor)
                                ControlCenterService.openSearch(route);
                            else
                                root.navigateRequested(route);
                        }
                        trailing: [
                            MaterialSymbol {
                                visible: row.interactive && row.enabled
                                text: "chevron_right"
                                iconSize: Appearance.list.trailingIconSize
                                fill: 1
                                color: Appearance.colors.colOnSurfaceVariant
                            },
                            SearchSelectMenuField {
                                visible: !!row.roleId
                                Layout.preferredWidth: Math.min(220, row.width * 0.42)
                                options: row.stateInfo?.candidates || []
                                value: row.stateInfo?.currentId || ""
                                placeholder: qsTranslate("DefaultAppsPage", "System default")
                                closeOnAccept: true
                                Accessible.name: row.title
                                onAccepted: value => DefaultApplicationsService.setRole(row.roleId, value)
                            }
                        ]
                    }
                }
            }
        }
    }
}

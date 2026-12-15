pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property bool presentationActive: false
    property bool layoutOnly: false
    property string currentSection: "overview"
    readonly property bool showingCards: !layoutOnly && currentSection === "cards"
    readonly property string subpageTitle: showingCards ? qsTr("Sidebar cards") : ""
    readonly property Item searchLeaf: layoutOnly ? layoutPage.searchLeaf : showingCards
                                                    ? cardsPage.searchLeaf : overview.searchLeaf
    readonly property bool monitoring: presentationActive && !layoutOnly && !showingCards
    readonly property var sideOptions: [
        {
            value: "left",
            label: qsTr("Left")
        },
        {
            value: "right",
            label: qsTr("Right")
        }
    ]
    readonly property bool cookieClockActive: UiPreferences.sidebarClockStyle === "cookie"
    readonly property var gpuOptions: root.monitoring ? buildGpuOptions() : []
    readonly property var capacityDiskOptions: root.monitoring ? buildCapacityDiskOptions() : []

    signal navigateRequested(string pageId)

    function openSection(section) {
        root.currentSection = !root.layoutOnly && section === "cards" ? "cards" : "overview";
    }

    function showOverview() {
        root.currentSection = "overview";
    }

    function goBack() {
        if (!root.showingCards)
            return false;
        root.showOverview();
        return true;
    }

    function closeChildWindows() {
        root.showOverview();
    }

    function openSearchPath(path, serial) {
        root.openSection(path.length ? path[0] : "overview");
        return "ready";
    }

    function gpuPciLabel(gpu) {
        const pciId = String(gpu.pciId || "");
        if (pciId !== "")
            return pciId;

        const id = String(gpu.id || "");
        return id.indexOf("pci:") === 0 ? id.slice(4) : id;
    }

    function buildGpuOptions() {
        const options = [
                  {
                      "value": "auto",
                      "label": qsTr("Auto")
                  }
              ];
        const names = ({});
        for (let index = 0; index < SystemMonitorService.gpus.length; index += 1) {
            const name = String(SystemMonitorService.gpus[index].name || qsTr("Graphics device"));
            names[name] = Number(names[name] || 0) + 1;
        }
        for (let index = 0; index < SystemMonitorService.gpus.length; index += 1) {
            const gpu = SystemMonitorService.gpus[index];
            const id = String(gpu.id || "");
            if (id === "")
                continue;

            const name = String(gpu.name || qsTr("Graphics device"));
            options.push({
                             "value": id,
                             "label": names[name] > 1 ? name + " · " + root.gpuPciLabel(gpu) : name
                         });
        }
        const preferred = UiPreferences.systemMonitorGpuId;
        if (preferred !== "auto") {
            let found = false;
            for (let index = 1; index < options.length; index += 1) {
                if (options[index].value === preferred) {
                    found = true;
                    break;
                }
            }
            if (!found)
                options.push({
                                 "value": preferred,
                                 "label": qsTr("%1 · Currently unavailable").arg(preferred)
                             });
        }
        return options;
    }

    function buildCapacityDiskOptions() {
        const language = I18nService.language;
        const options = [
                  {
                      "value": "follow-io",
                      "label": qsTr("Follow Disk I/O card")
                  }
              ];
        for (let index = 0; index < SystemMonitorService.disks.length; index += 1) {
            const device = String(SystemMonitorService.disks[index].device || "");
            if (device !== "")
                options.push({
                                 "value": device,
                                 "label": device
                             });
        }
        const preferred = UiPreferences.storageCapacityDiskDevice;
        if (preferred !== "follow-io") {
            let found = false;
            for (let index = 1; index < options.length; index += 1) {
                if (options[index].value === preferred) {
                    found = true;
                    break;
                }
            }
            if (!found)
                options.push({
                                 "value": preferred,
                                 "label": qsTr("%1 · Currently unavailable").arg(preferred)
                             });
        }
        return options;
    }

    // The desktop layout and card list do not need a hardware monitor subscription.
    onMonitoringChanged: SystemMonitorService.setConsumerModules("general-sidebar-settings", monitoring
                                                                 ? ["gpu", "disk"] : [])
    Component.onDestruction: if (root.monitoring)
                                 SystemMonitorService.clearConsumer("general-sidebar-settings")

    SettingsListPage {
        id: overview
        anchors.fill: parent
        hubPage: true
        active: !root.layoutOnly && !root.showingCards

        SettingsListGroup {
            id: searchSection0
            title: searchAnchor0.title
            SettingsSearchAnchor {
                id: searchAnchor0
                registerAnchor: !root.layoutOnly
                target: searchSection0
                declaration:
                    '{"id":"general.sidebar.section.sidebars","route":"general.sidebar","title":"Sidebars","context":"GeneralSidebarPage","icon":"side_navigation","aliases":[]}'
            }

            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Dashboard sidebar position")
                trailing: StyledButtonGroup {
                    buttonHeight: 36
                    model: root.sideOptions
                    currentValue: PersonalizationConfig.dashboardSidebarSide
                    onValueSelected: value => PersonalizationConfig.setDashboardSidebarSide(value)
                }
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Quick settings sidebar position")
                trailing: StyledButtonGroup {
                    buttonHeight: 36
                    model: root.sideOptions
                    currentValue: PersonalizationConfig.quickSettingsSidebarSide
                    onValueSelected: value => PersonalizationConfig.setQuickSettingsSidebarSide(value)
                }
            }
            SettingsToggle {
                title: qsTr("Keep sidebar loaded")
                supportingText: qsTr("Opens faster next time, but uses more memory")
                checked: PersonalizationConfig.keepSidebarsLoaded
                onToggled: value => PersonalizationConfig.setKeepSidebarsLoaded(value)
            }
            SettingsLink {
                title: qsTr("Sidebar cards")
                iconName: "widgets"
                onClicked: root.openSection("cards")
            }
            SettingsLink {
                title: SpotlightCatalog.title("desktop-layout")
                iconName: "dashboard_customize"
                onClicked: root.navigateRequested("desktop-layout")
            }
        }

        SettingsListGroup {
            id: searchSection2
            title: searchAnchor2.title
            SettingsSearchAnchor {
                id: searchAnchor2
                registerAnchor: !root.layoutOnly
                target: searchSection2
                declaration:
                    '{"id":"general.sidebar.section.clock-style","route":"general.sidebar","title":"Clock style","context":"GeneralSidebarPage","icon":"side_navigation","aliases":[]}'
            }

            SettingsRow {
                Layout.fillWidth: true
                title: searchAnchor2.title
                trailing: StyledButtonGroup {
                    buttonHeight: 36
                    model: [
                        {
                            value: "digital",
                            label: qsTr("Digital")
                        },
                        {
                            value: "cookie",
                            label: qsTr("Cookie")
                        }
                    ]
                    currentValue: UiPreferences.sidebarClockStyle
                    onValueSelected: value => UiPreferences.setSidebarClockStyle(value)
                }
            }
            CollapseArea {
                expanded: root.cookieClockActive
                SettingsChoice {
                    title: qsTr("Dial style")
                    options: [
                        {
                            value: "none",
                            label: qsTr("None")
                        },
                        {
                            value: "dots",
                            label: qsTr("Dots")
                        },
                        {
                            value: "full",
                            label: qsTr("Full")
                        },
                        {
                            value: "numbers",
                            label: qsTr("Digital")
                        }
                    ]
                    value: UiPreferences.sidebarCookieDialStyle
                    onAccepted: value => UiPreferences.setSidebarCookieDialStyle(value)
                }
                SettingsChoice {
                    title: qsTr("Date style")
                    options: [
                        {
                            value: "hide",
                            label: qsTr("None")
                        },
                        {
                            value: "bubble",
                            label: qsTr("Bubble")
                        },
                        {
                            value: "border",
                            label: qsTr("Border")
                        },
                        {
                            value: "rect",
                            label: qsTr("Rect")
                        }
                    ]
                    value: UiPreferences.sidebarCookieDateStyle
                    onAccepted: value => UiPreferences.setSidebarCookieDateStyle(value)
                }
                SettingsSlider {
                    title: qsTr("Sides")
                    supportingText: qsTr("0 or 1 produces a circle; up to 40 sides")
                    from: 0
                    to: 40
                    stepSize: 1
                    value: UiPreferences.sidebarCookieSides
                    onMoved: value => UiPreferences.setSidebarCookieSides(value)
                }
                SettingsToggle {
                    title: qsTr("Constantly rotate")
                    checked: UiPreferences.sidebarCookieConstantlyRotate
                    onToggled: value => UiPreferences.setSidebarCookieConstantlyRotate(value)
                }
                SettingsToggle {
                    enabled: UiPreferences.sidebarCookieDialStyle === "dots"
                             || UiPreferences.sidebarCookieDialStyle === "full"
                    title: qsTr("Hour marks")
                    supportingText: qsTr("Available with Dots or Full dials")
                    checked: UiPreferences.sidebarCookieHourMarks
                    onToggled: value => UiPreferences.setSidebarCookieHourMarks(value)
                }
                SettingsToggle {
                    enabled: UiPreferences.sidebarCookieDialStyle !== "numbers"
                    title: qsTr("Digits in the middle")
                    supportingText: qsTr("Unavailable with the Numbers dial")
                    checked: UiPreferences.sidebarCookieTimeIndicators
                    onToggled: value => UiPreferences.setSidebarCookieTimeIndicators(value)
                }
                SettingsChoice {
                    title: qsTr("Hour hand")
                    options: [
                        {
                            value: "hide",
                            label: qsTr("None")
                        },
                        {
                            value: "classic",
                            label: qsTr("Classic")
                        },
                        {
                            value: "hollow",
                            label: qsTr("Hollow")
                        },
                        {
                            value: "fill",
                            label: qsTr("Fill")
                        }
                    ]
                    value: UiPreferences.sidebarCookieHourHandStyle
                    onAccepted: value => UiPreferences.setSidebarCookieHourHandStyle(value)
                }
                SettingsChoice {
                    title: qsTr("Minute hand")
                    options: [
                        {
                            value: "hide",
                            label: qsTr("None")
                        },
                        {
                            value: "classic",
                            label: qsTr("Classic")
                        },
                        {
                            value: "thin",
                            label: qsTr("Thin")
                        },
                        {
                            value: "medium",
                            label: qsTr("Medium")
                        },
                        {
                            value: "bold",
                            label: qsTr("Bold")
                        }
                    ]
                    value: UiPreferences.sidebarCookieMinuteHandStyle
                    onAccepted: value => UiPreferences.setSidebarCookieMinuteHandStyle(value)
                }
                SettingsChoice {
                    title: qsTr("Second hand")
                    options: [
                        {
                            value: "hide",
                            label: qsTr("None")
                        },
                        {
                            value: "classic",
                            label: qsTr("Classic")
                        },
                        {
                            value: "line",
                            label: qsTr("Line")
                        },
                        {
                            value: "dot",
                            label: qsTr("Dots")
                        }
                    ]
                    value: UiPreferences.sidebarCookieSecondHandStyle
                    onAccepted: value => UiPreferences.setSidebarCookieSecondHandStyle(value)
                }
            }
        }

        SettingsListGroup {
            id: searchSection3
            title: searchAnchor3.title
            SettingsSearchAnchor {
                id: searchAnchor3
                registerAnchor: !root.layoutOnly
                target: searchSection3
                declaration:
                    '{"id":"general.sidebar.section.system-cards","route":"general.sidebar","title":"System cards","context":"GeneralSidebarPage","icon":"side_navigation","aliases":[]}'
            }

            SettingsChoice {
                title: qsTr("GPU")
                supportingText: qsTr("Select the graphics device shown by the GPU card")
                options: root.gpuOptions
                value: UiPreferences.systemMonitorGpuId
                placeholder: qsTr("Auto")
                onAccepted: value => UiPreferences.setSystemMonitorGpuId(value)
            }

            SliderRow {
                id: intervalRow
                Layout.fillWidth: true
                title: qsTr("System monitor snapshot interval")
                trailing: SettingsInlineField {
                    Layout.preferredWidth: 150
                    Accessible.name: qsTr("Interval")
                    text: String(UiPreferences.systemMonitorIntervalMs)
                    error: text.length === 0 || !acceptableInput
                    inputMethodHints: Qt.ImhDigitsOnly
                    trailingContentWidth: 40
                    onEditingFinished: {
                        if (acceptableInput)
                            UiPreferences.setSystemMonitorIntervalMs(text);
                        text = Qt.binding(() => String(UiPreferences.systemMonitorIntervalMs));
                    }
                    validator: IntValidator {
                        bottom: 100
                        top: 60000
                    }
                    trailingContent: Component {
                        Text {
                            anchors.fill: parent
                            text: qsTr("ms")
                            color: Appearance.colors.colOnSurfaceVariant
                            font.family: Typography.bodyMedium.family
                            font.pixelSize: Typography.bodyMedium.pixelSize
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }
                }
                MaterialSplitSlider {
                    Layout.fillWidth: true
                    configuration: MaterialSplitSlider.Configuration.S
                    from: 100
                    to: 60000
                    stepSize: 1
                    value: UiPreferences.systemMonitorIntervalMs
                    valueAnimationVelocity: (to - from) * 4
                    tooltipContent: qsTr("%1 ms").arg(Math.round(value))
                    Accessible.name: intervalRow.title
                    // Each change restarts the monitor stream. Commit a drag only on release.
                    onMoved: if (!pressed)
                                 UiPreferences.setSystemMonitorIntervalMs(value)
                    onPressedChanged: if (!pressed)
                                          UiPreferences.setSystemMonitorIntervalMs(value)
                }
            }
            SettingsChoice {
                title: qsTr("Disk capacity")
                supportingText: qsTr("Select the physical disk shown by the capacity card")
                options: root.capacityDiskOptions
                value: UiPreferences.storageCapacityDiskDevice
                placeholder: qsTr("Follow Disk I/O card")
                onAccepted: value => UiPreferences.setStorageCapacityDiskDevice(value)
            }
        }
    }

    SettingsListPage {
        id: cardsPage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        active: root.showingCards
        SettingsListGroup {
            Repeater {
                model: SystemCardService.cardIds
                delegate: SettingsToggle {
                    id: cardRow
                    required property string modelData
                    required property int index
                    readonly property var cardState: SystemCardService.card(cardRow.modelData)
                    segmentIndex: cardRow.index
                    segmentCount: SystemCardService.cardIds.length
                    iconName: SystemCardService.cardIcon(cardRow.modelData)
                    title: SystemCardService.cardName(cardRow.modelData)
                    supportingText: cardState?.container === "desktop" ? qsTr("Desktop") : qsTr("Sidebar")
                    enabled: !!cardState
                    checked: cardState?.enabled ?? false
                    onToggled: value => SystemCardService.setCardEnabled(cardRow.modelData, value)
                }
            }
        }
    }

    SettingsListPage {
        id: layoutPage
        anchors.fill: parent
        active: root.layoutOnly
        SettingsListGroup {
            id: searchSection1
            title: qsTr("Arrangement")
            SettingsSearchAnchor {
                id: searchAnchor1
                registerAnchor: root.layoutOnly
                target: searchSection1
                declaration:
                    '{"id":"general.sidebar.section.desktop-card-layout","route":"desktop-layout","title":"Desktop card layout","context":"GeneralSidebarPage","icon":"side_navigation","aliases":[]}'
            }
            SettingsChoice {
                title: qsTr("Arrangement")
                options: [
                    {
                        value: "free",
                        label: qsTr("Free drag")
                    },
                    {
                        value: "leastBusy",
                        label: qsTr("Least busy")
                    },
                    {
                        value: "mostBusy",
                        label: qsTr("Most busy")
                    },
                    {
                        value: "screenTopLeft",
                        label: qsTr("Top left")
                    },
                    {
                        value: "screenTopRight",
                        label: qsTr("Top right")
                    },
                    {
                        value: "screenBottomLeft",
                        label: qsTr("Bottom left")
                    },
                    {
                        value: "screenBottomRight",
                        label: qsTr("Bottom right")
                    },
                    {
                        value: "screenCenter",
                        label: qsTr("Center")
                    }
                ]
                value: SystemCardService.globalDesktopLayoutMode
                onAccepted: value => SystemCardService.setGlobalDesktopLayoutMode(value)
            }
        }
        SettingsListGroup {
            title: qsTr("Grid")
            SettingsToggle {
                title: qsTr("Snap desktop cards to grid")
                checked: PersonalizationConfig.desktopCardGridSnapEnabled
                onToggled: value => PersonalizationConfig.setDesktopCardGridSnapEnabled(value)
            }
            SettingsToggle {
                title: qsTr("Show desktop grid while dragging")
                checked: PersonalizationConfig.desktopCardGridVisibleWhileDragging
                onToggled: value => PersonalizationConfig.setDesktopCardGridVisibleWhileDragging(value)
            }
        }
    }
}

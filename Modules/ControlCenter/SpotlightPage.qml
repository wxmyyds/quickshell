pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common
import qs.Services

SettingsListPage {
    Component.onCompleted: ClipboardService.loadHistoryConfig()
    function closeChildWindows() {
        appStylePicker.closeMenu();
        appOrderPicker.closeMenu();
        clipboardStylePicker.closeMenu();
        enginePicker.closeMenu();
    }
    SettingsListGroup {
        id: searchSection0
        Layout.fillWidth: true

        title: searchAnchor0.title
        SettingsSearchAnchor {
            id: searchAnchor0
            target: searchSection0
            declaration:
                '{"id":"general.spotlight.section.applications","route":"general.spotlight","title":"Applications","context":"SpotlightPage","icon":"search","aliases":[]}'
        }

        SettingsChoice {
            id: appStylePicker
            title: qsTr("Layout")
            options: [
                {
                    value: "list",
                    label: qsTr("List")
                },
                {
                    value: "grid",
                    label: qsTr("Grid")
                }
            ]
            value: UiPreferences.spotlightAppStyle
            onAccepted: value => UiPreferences.setSpotlightAppStyle(value)
        }
        SettingsChoice {
            id: appOrderPicker
            title: qsTr("Application order")
            options: [
                {
                    value: "smart",
                    label: qsTr("Smart")
                },
                {
                    value: "most-used",
                    label: qsTr("Most used")
                },
                {
                    value: "recently-used",
                    label: qsTr("Recently used")
                },
                {
                    value: "name",
                    label: qsTr("Name")
                }
            ]
            value: UiPreferences.spotlightAppOrder
            onAccepted: value => UiPreferences.setSpotlightAppOrder(value)
        }
    }

    SettingsListGroup {
        id: searchSection1
        Layout.fillWidth: true

        title: searchAnchor1.title
        SettingsSearchAnchor {
            id: searchAnchor1
            target: searchSection1
            declaration:
                '{"id":"general.spotlight.section.web-search","route":"general.spotlight","title":"Web search","context":"SpotlightPage","icon":"search","aliases":[]}'
        }

        SettingsChoice {
            id: enginePicker
            title: qsTr("Search engine")
            options: SpotlightSearchService.searchEngines
            value: UiPreferences.spotlightSearchEngine
            valueRole: "id"
            onAccepted: value => {
                return UiPreferences.setSpotlightSearchEngine(value);
            }
            leadingDelegate: Component {
                Image {
                    property var optionData: null
                    source: optionData ? Qt.resolvedUrl("../../assets/icons/search-engines/"
                                                        + optionData.icon) : ""
                    sourceSize.width: Metrics.iconM * 2
                    sourceSize.height: Metrics.iconM * 2
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }
        }
    }

    SettingsListGroup {
        id: searchSection2
        Layout.fillWidth: true

        title: searchAnchor2.title
        SettingsSearchAnchor {
            id: searchAnchor2
            target: searchSection2
            declaration:
                '{"id":"general.spotlight.section.clipboard","route":"general.spotlight","title":"Clipboard","context":"SpotlightPage","icon":"search","aliases":[]}'
        }

        SettingsChoice {
            id: clipboardStylePicker
            title: qsTr("Layout")
            options: [
                {
                    value: "default",
                    label: qsTr("Default")
                },
                {
                    value: "details",
                    label: qsTr("Details")
                }
            ]
            value: UiPreferences.spotlightClipboardStyle
            onAccepted: value => UiPreferences.setSpotlightClipboardStyle(value)
        }

        SettingsSlider {
            title: qsTr("History limit")
            from: 50
            to: 750
            stepSize: 50
            value: ClipboardService.historyLimit
            enabled: ClipboardService.historyConfigLoaded && !ClipboardService.historyConfigBusy
            onCommitted: value => ClipboardService.setHistoryLimit(value)
        }
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !!ClipboardService.historyConfigError
        tone: "error"
        message: ClipboardService.historyConfigError?.message || ""
    }
}

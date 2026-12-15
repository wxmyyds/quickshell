import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var parentModal: null
    property bool presentationActive: false

    property bool locationOpen: false
    readonly property string subpageTitle: locationOpen ? qsTr("Location") : ""
    readonly property Item searchLeaf: locationOpen ? locationPage.searchLeaf : mainScroll.searchLeaf
    readonly property var units: [
        {
            value: "celsius",
            label: "°C"
        },
        {
            value: "fahrenheit",
            label: "°F"
        }
    ]
    readonly property bool mapTilerSelected: UiPreferences.weatherMapBaseProvider === "maptiler"
    readonly property bool openWeatherSelected: UiPreferences.weatherMapOverlayProvider === "openweather"
    function goBack() {
        if (!locationOpen)
            return false;
        locationPicker.closeChildWindows();
        locationOpen = false;
        return true;
    }
    function openSearchPath(path, serial) {
        const entry = ControlCenterService.searchTarget;
        if (entry?.id === "general.language-region.section.region-weather-location") {
            locationOpen = true;
            return "ready";
        }
        goBack();
        if ((entry?.id === "general.language-region.maptiler" || entry?.id
             === "general.language-region.openweather") && !SpotlightCatalog.available(entry))
            return "cancelled";
        return "ready";
    }

    SettingsSearchAnchor {
        target: mapTilerField
        declaration:
            '{"id":"general.language-region.maptiler","route":"general.language-region","title":"MapTiler API key","context":"LanguageAndRegionPage","icon":"key","aliases":[]}'
    }
    SettingsSearchAnchor {
        target: openWeatherField
        declaration:
            '{"id":"general.language-region.openweather","route":"general.language-region","title":"OpenWeather API key","context":"LanguageAndRegionPage","icon":"key","aliases":[]}'
    }

    function closeChildWindows() {
        goBack();
    }

    onPresentationActiveChanged: {
        if (!presentationActive)
            goBack();
    }

    SettingsListPage {
        id: locationPage
        anchors.fill: parent
        active: root.locationOpen
        SettingsListGroup {
            id: locationGroup
            title: qsTr("Weather location")
            SettingsSearchAnchor {
                target: locationGroup
                declaration:
                    '{"id":"general.language-region.section.region-weather-location","route":"general.language-region","title":"Region & weather location","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
            }
            LocationPicker {
                id: locationPicker
                Layout.fillWidth: true
                settingsField: true
                parentModal: root.parentModal
                active: root.presentationActive && root.locationOpen
            }
        }
    }
    SettingsListPage {
        id: mainScroll
        anchors.fill: parent
        hubPage: true
        active: !root.locationOpen
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: I18nService.lastError !== ""
            message: I18nService.lastError
            tone: "error"
        }
        SettingsListGroup {
            id: languageGroup
            title: qsTr("Language")
            SettingsSearchAnchor {
                target: languageGroup
                declaration:
                    '{"id":"general.language-region.section.language","route":"general.language-region","title":"Language","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
            }
            SettingsChoice {
                title: qsTr("Interface language")
                options: I18nService.supportedLanguages.map(language => ({
                    label: language.label,
                    value: language.code
                }))
                value: UiPreferences.language
                placeholder: qsTr("Select language")
                onAccepted: value => UiPreferences.setLanguage(value)
            }
            SettingsSearchAnchor {
                target: clockFormat
                declaration:
                    '{"id":"general.language-region.section.time-date","route":"general.language-region","title":"Time & date","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
            }
            SettingsRow {
                id: clockFormat
                Layout.fillWidth: true
                title: qsTr("Clock format")
                trailing: StyledButtonGroup {
                    model: [
                        {
                            value: "24",
                            label: qsTr("24-hour")
                        },
                        {
                            value: "12",
                            label: qsTr("12-hour")
                        }
                    ]
                    currentValue: UiPreferences.useTwelveHourClock ? "12" : "24"
                    buttonMinWidth: 78
                    onValueSelected: value => UiPreferences.setUseTwelveHourClock(value === "12")
                }
            }
        }
        SettingsListGroup {
            title: qsTr("Region")
            SettingsLink {
                title: qsTr("Location")
                iconName: "location_on"
                stateText: WeatherPlugin.locationName
                onClicked: root.locationOpen = true
            }
        }
        SettingsListGroup {
            id: unitGroup
            title: qsTr("Units")
            SettingsSearchAnchor {
                target: unitGroup
                declaration:
                    '{"id":"general.language-region.section.units","route":"general.language-region","title":"Units","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Weather temperature")
                trailing: StyledButtonGroup {
                    model: root.units
                    currentValue: UiPreferences.weatherTemperatureUnit
                    buttonMinWidth: 56
                    onValueSelected: value => UiPreferences.setWeatherTemperatureUnit(value)
                }
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Hardware temperature")
                trailing: StyledButtonGroup {
                    model: root.units
                    currentValue: UiPreferences.systemTemperatureUnit
                    buttonMinWidth: 56
                    onValueSelected: value => UiPreferences.setSystemTemperatureUnit(value)
                }
            }
        }
        SettingsListGroup {
            id: services
            title: qsTr("Services")
            SettingsSearchAnchor {
                target: services
                declaration:
                    '{"id":"general.language-region.section.weather-map","route":"general.language-region","title":"Weather map","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
            }
            SettingsChoice {
                title: qsTr("Base map service")
                options: [
                    {
                        value: "openfreemap",
                        label: "OpenFreeMap"
                    },
                    {
                        value: "maptiler",
                        label: "MapTiler"
                    }
                ]
                value: UiPreferences.weatherMapBaseProvider
                onAccepted: value => UiPreferences.setWeatherMapBaseProvider(value)
            }
            CollapseArea {
                expanded: root.mapTilerSelected
                MapTilerApiSettingsCard {
                    id: mapTilerField
                    labelText: qsTr("MapTiler API key")
                    fallbackText: qsTr("MapTiler is not configured; using OpenFreeMap")
                    editing: root.presentationActive && !root.locationOpen && root.mapTilerSelected
                }
            }
            SettingsChoice {
                title: qsTr("Weather layer service")
                options: [
                    {
                        value: "rainviewer",
                        label: "RainViewer"
                    },
                    {
                        value: "openweather",
                        label: "OpenWeather"
                    }
                ]
                value: UiPreferences.weatherMapOverlayProvider
                onAccepted: value => UiPreferences.setWeatherMapOverlayProvider(value)
            }
            CollapseArea {
                expanded: root.openWeatherSelected
                OpenWeatherApiSettingsCard {
                    id: openWeatherField
                    labelText: qsTr("OpenWeather API key")
                    fallbackText: qsTr("OpenWeather is not configured; using RainViewer")
                    editing: root.presentationActive && !root.locationOpen && root.openWeatherSelected
                }
            }
        }
    }
}

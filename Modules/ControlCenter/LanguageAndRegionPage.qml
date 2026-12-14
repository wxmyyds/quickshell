import QtQuick
import QtQuick.Layouts
import Clavis.WeatherMap
import qs.Common
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var parentModal: null
    property bool presentationActive: false

    property bool externalHeader: false
    readonly property string subpageTitle: !keyPageOpen ? "" : keyService === "maptiler" ? qsTr(
                                                                                               "MapTiler API key") :
                                                                                           qsTr("OpenWeather API key")
    readonly property Item searchLeaf: keyPageOpen ? keyScroll : mainScroll
    readonly property bool mapTilerSelected: UiPreferences.weatherMapBaseProvider === "maptiler"
    readonly property bool openWeatherSelected: UiPreferences.weatherMapOverlayProvider === "openweather"
    property string keyService: ""
    readonly property bool keyPageOpen: keyService !== ""

    function keyDescription(status, configured, fallback) {
        if (status === "keychain_error")
            return qsTranslate("WeatherServiceApiKeyCard", "Could not read key");
        if (!WeatherMapPlugin.credentialsReady)
            return "";
        return configured ? qsTranslate("WeatherServiceApiKeyCard", "Key saved") : fallback;
    }

    function goBack() {
        if (!keyPageOpen)
            return false;
        keyService = "";
        return true;
    }

    function openSearchPath(path, serial) {
        const entry = ControlCenterService.searchTarget;
        if (entry?.id === "general.language-region.maptiler" || entry?.id
                === "general.language-region.openweather") {
            if (!SpotlightCatalog.available(entry))
                return "cancelled";
            keyService = entry.id === "general.language-region.maptiler" ? "maptiler" : "openweather";
            return card.item ? "ready" : "loading";
        }
        goBack();
        return "ready";
    }

    SettingsSearchAnchor {
        target: keyScroll
        declaration:
            '{"id":"general.language-region.maptiler","route":"general.language-region","title":"MapTiler API key","context":"LanguageAndRegionPage","icon":"key","aliases":[]}'
    }
    SettingsSearchAnchor {
        target: keyScroll
        declaration:
            '{"id":"general.language-region.openweather","route":"general.language-region","title":"OpenWeather API key","context":"LanguageAndRegionPage","icon":"key","aliases":[]}'
    }

    function closeChildWindows() {
        locationPicker.closeChildWindows();
        goBack();
    }

    onPresentationActiveChanged: {
        if (!presentationActive)
            goBack();
    }
    onMapTilerSelectedChanged: {
        if (!mapTilerSelected && keyService === "maptiler")
            goBack();
    }
    onOpenWeatherSelectedChanged: {
        if (!openWeatherSelected && keyService === "openweather")
            goBack();
    }

    ColumnLayout {
        anchors.fill: parent
        visible: root.keyPageOpen
        spacing: 0

        GeneralSubpageHeader {
            Layout.fillWidth: true
            visible: !root.externalHeader
            title: root.subpageTitle
            backAccessibleName: qsTr("Back")
            iconName: ""
            onBackRequested: root.goBack()
        }

        StyledFlickable {
            id: keyScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: card.height + Metrics.pageMargin * 2

            Loader {
                id: card
                onLoaded: ControlCenterService.retrySearch()
                width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
                x: (root.width - width) / 2
                y: Metrics.pageMargin
                sourceComponent: !root.keyPageOpen ? null : root.keyService === "maptiler" ? mapTilerCard :
                                                                                             openWeatherCard
            }
        }
    }

    Component {
        id: mapTilerCard
        MapTilerApiSettingsCard {}
    }
    Component {
        id: openWeatherCard
        OpenWeatherApiSettingsCard {}
    }

    StyledFlickable {
        id: mainScroll
        anchors.fill: parent
        visible: !root.keyPageOpen
        contentWidth: width
        contentHeight: contentColumn.implicitHeight + Metrics.pageMargin * 2

        ColumnLayout {
            id: contentColumn

            width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
            x: Math.max(Metrics.pageMargin, (root.width - width) / 2)
            y: Metrics.pageMargin
            spacing: Metrics.spacingXL

            SettingsSection {
                id: searchSection0
                Layout.fillWidth: true
                flat: true
                title: searchAnchor0.title
                SettingsSearchAnchor {
                    id: searchAnchor0
                    target: searchSection0
                    declaration:
                        '{"id":"general.language-region.section.language","route":"general.language-region","title":"Language","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
                }
                iconName: "translate"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Interface language")

                    trailing: SearchSelectMenuField {
                        Layout.preferredWidth: 190
                        options: I18nService.supportedLanguages
                        value: UiPreferences.language
                        placeholder: qsTr("Select language")
                        textRole: "label"
                        valueRole: "code"
                        closeOnAccept: true
                        onAccepted: value => {
                            return UiPreferences.setLanguage(value);
                        }
                    }
                }
            }

            SettingsSection {
                id: searchSection1
                Layout.fillWidth: true
                flat: true
                title: searchAnchor1.title
                SettingsSearchAnchor {
                    id: searchAnchor1
                    target: searchSection1
                    declaration:
                        '{"id":"general.language-region.section.region-weather-location","route":"general.language-region","title":"Region & weather location","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
                }
                iconName: "map"

                LocationPicker {
                    id: locationPicker

                    Layout.fillWidth: true
                    parentModal: root.parentModal
                    active: root.presentationActive && mainScroll.visible
                }
            }

            SettingsSection {
                id: searchSection2
                Layout.fillWidth: true
                flat: true
                title: searchAnchor2.title
                SettingsSearchAnchor {
                    id: searchAnchor2
                    target: searchSection2
                    declaration:
                        '{"id":"general.language-region.section.weather-map","route":"general.language-region","title":"Weather map","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
                }
                iconName: "layers"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Base map service")

                    trailing: SearchSelectMenuField {
                        options: [
                            {
                                "value": "openfreemap",
                                "label": "OpenFreeMap"
                            },
                            {
                                "value": "maptiler",
                                "label": "MapTiler"
                            }
                        ]
                        value: UiPreferences.weatherMapBaseProvider
                        Layout.preferredWidth: 200
                        closeOnAccept: true
                        Accessible.name: qsTr("Base map service")
                        onAccepted: value => {
                            return UiPreferences.setWeatherMapBaseProvider(value);
                        }
                    }
                }

                SettingsActionRow {
                    Layout.fillWidth: true
                    visible: root.mapTilerSelected
                    text: qsTr("MapTiler API key")
                    description: root.keyDescription(WeatherMapPlugin.mapTilerStatus,
                                                     WeatherMapPlugin.mapTilerConfigured, qsTr(
                                                         "MapTiler is not configured; using OpenFreeMap"))
                    iconName: WeatherMapPlugin.mapTilerConfigured ? "key" : "key_off"
                    trailingIconName: "chevron_right"
                    onClicked: root.keyService = "maptiler"
                }

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Weather layer service")

                    trailing: SearchSelectMenuField {
                        options: [
                            {
                                "value": "rainviewer",
                                "label": "RainViewer"
                            },
                            {
                                "value": "openweather",
                                "label": "OpenWeather"
                            }
                        ]
                        value: UiPreferences.weatherMapOverlayProvider
                        Layout.preferredWidth: 200
                        closeOnAccept: true
                        Accessible.name: qsTr("Weather layer service")
                        onAccepted: value => {
                            return UiPreferences.setWeatherMapOverlayProvider(value);
                        }
                    }
                }

                SettingsActionRow {
                    Layout.fillWidth: true
                    visible: root.openWeatherSelected
                    text: qsTr("OpenWeather API key")
                    description: root.keyDescription(WeatherMapPlugin.status, WeatherMapPlugin.apiConfigured,
                                                     qsTr("OpenWeather is not configured; using RainViewer"))
                    iconName: WeatherMapPlugin.apiConfigured ? "key" : "key_off"
                    trailingIconName: "chevron_right"
                    onClicked: root.keyService = "openweather"
                }
            }

            SettingsSection {
                id: searchSection3
                Layout.fillWidth: true
                flat: true
                title: searchAnchor3.title
                SettingsSearchAnchor {
                    id: searchAnchor3
                    target: searchSection3
                    declaration:
                        '{"id":"general.language-region.section.units","route":"general.language-region","title":"Units","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
                }
                iconName: "thermostat"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Weather temperature")

                    trailing: StyledButtonGroup {
                        model: [({
                                     "value": "celsius",
                                     "label": "°C"
                                 }), ({
                                          "value": "fahrenheit",
                                          "label": "°F"
                                      })]
                        currentValue: UiPreferences.weatherTemperatureUnit
                        buttonMinWidth: 56
                        onValueSelected: value => {
                            return UiPreferences.setWeatherTemperatureUnit(value);
                        }
                    }
                }

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Hardware temperature")

                    trailing: StyledButtonGroup {
                        model: [({
                                     "value": "celsius",
                                     "label": "°C"
                                 }), ({
                                          "value": "fahrenheit",
                                          "label": "°F"
                                      })]
                        currentValue: UiPreferences.systemTemperatureUnit
                        buttonMinWidth: 56
                        onValueSelected: value => {
                            return UiPreferences.setSystemTemperatureUnit(value);
                        }
                    }
                }
            }

            SettingsSection {
                id: searchSection4
                Layout.fillWidth: true
                flat: true
                title: searchAnchor4.title
                SettingsSearchAnchor {
                    id: searchAnchor4
                    target: searchSection4
                    declaration:
                        '{"id":"general.language-region.section.time-date","route":"general.language-region","title":"Time & date","context":"LanguageAndRegionPage","icon":"language","aliases":[]}'
                }
                iconName: "schedule"

                SettingsRow {
                    Layout.fillWidth: true
                    title: qsTr("Clock format")

                    trailing: StyledButtonGroup {
                        model: [({
                                     "value": "24",
                                     "label": qsTr("24-hour")
                                 }), ({
                                          "value": "12",
                                          "label": qsTr("12-hour")
                                      })]
                        currentValue: UiPreferences.useTwelveHourClock ? "12" : "24"
                        buttonMinWidth: 78
                        onValueSelected: value => {
                            return UiPreferences.setUseTwelveHourClock(value === "12");
                        }
                    }
                }
            }
        }
    }
}

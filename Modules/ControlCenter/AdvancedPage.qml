pragma ComponentBehavior: Bound
import QtQuick
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    signal navigateRequested(string pageId)
    SettingsListGroup {
        SettingsLink {
            title: SpotlightCatalog.title("templates")
            iconName: "palette"
            onClicked: root.navigateRequested("templates")
        }
    }
    SettingsSearchAnchor {
        id: searchAnchor0
        target: searchSection0
        declaration:
            '{"id":"advanced.section.map-and-weather-services","route":"advanced","title":"Map and weather services","context":"AdvancedPage","icon":"tune","aliases":[]}'
    }
    SettingsListGroup {
        id: searchSection0
        title: searchAnchor0.title
        visible: (UiPreferences.weatherMapBaseProvider === "maptiler"
                  || UiPreferences.weatherMapOverlayProvider === "openweather")
        SettingsLink {
            visible: UiPreferences.weatherMapBaseProvider === "maptiler"
            title: qsTranslate("LanguageAndRegionPage", "MapTiler API key")
            iconName: "key"
            onClicked: ControlCenterService.openSearch("general.language-region.maptiler")
        }
        SettingsLink {
            visible: UiPreferences.weatherMapOverlayProvider === "openweather"
            title: qsTranslate("LanguageAndRegionPage", "OpenWeather API key")
            iconName: "key"
            onClicked: ControlCenterService.openSearch("general.language-region.openweather")
        }
    }
}

import QtQuick
import QtTest
import "../../Modules/ControlCenter/SettingsNavigation.js" as Navigation

TestCase {
    name: "SettingsNavigation"
    function test_destinations_data() {
        return [
                    {
                        tag: "network-internet.hotspot",
                        section: "network-internet"
                    },
                    {
                        tag: "network-internet.hotspot.settings",
                        section: "network-internet"
                    },
                    {
                        tag: "apps.management",
                        section: "apps"
                    },
                    {
                        tag: "general.default-apps",
                        section: "apps"
                    }
                ];
    }
    function test_destinations(data) {
        compare(Navigation.category(data.tag), data.section);
    }
}

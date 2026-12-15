import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import "../../Common/functions/DisplaySchedule.js" as Schedule

Item {
    id: root
    property real contentPadding: 0
    property bool searchAnchorsEnabled: true
    property bool eyeComfortOnly: false
    property bool eyeComfortOpen: false
    // The Night Mode quick settings panel embeds this page without search anchors.
    readonly property bool showingEyeComfort: eyeComfortOnly || !searchAnchorsEnabled || eyeComfortOpen
    readonly property bool showSchedule: showingEyeComfort && preferences.nightEnabled
    readonly property var preferences: DisplayColor.preferences

    readonly property string subpageTitle: eyeComfortOpen && !eyeComfortOnly ? qsTr("Eye comfort") : ""
    readonly property Item searchLeaf: showingEyeComfort ? eyePage.searchLeaf : colorPage.searchLeaf
    function openSearchPath(path, serial) {
        const id = ControlCenterService.searchTarget?.id;
        eyeComfortOpen = id === searchAnchor1.entry.id || id === searchAnchor2.entry.id;
        return "ready";
    }

    function goBack() {
        if (!eyeComfortOpen || eyeComfortOnly || !searchAnchorsEnabled)
            return false;
        eyeComfortOpen = false;
        return true;
    }

    function timeText(minutes) {
        return Math.floor(minutes / 60).toString().padStart(2, "0") + ":" + (minutes % 60).toString().padStart(
                    2, "0");
    }
    function setTime(key, text) {
        const parts = text.split(":").map(Number);
        if (parts.length === 2 && parts[0] >= 0 && parts[0] < 24 && parts[1] >= 0 && parts[1] < 60)
            DisplayColor.setPreference(key, parts[0] * 60 + parts[1]);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.contentPadding
        spacing: Metrics.spacingS
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: !DisplayColor.available
            message: qsTr("The compositor does not provide Gamma control")
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: DisplayColor.error !== ""
            tone: "error"
            message: DisplayColor.error
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            SettingsListPage {
                id: colorPage
                anchors.fill: parent
                hubPage: true
                active: !root.showingEyeComfort
                SettingsListGroup {
                    id: searchSection0
                    Layout.fillWidth: true
                    title: searchAnchor0.title
                    SettingsSearchAnchor {
                        id: searchAnchor0
                        registerAnchor: root.searchAnchorsEnabled
                        target: searchSection0
                        declaration:
                            '{"id":"general.displays.gamma.section.color","route":"general.displays.gamma","title":"Color","context":"GammaControlPage","icon":"brightness_6","aliases":[]}'
                    }
                    enabled: DisplayColor.ready
                    SettingsSlider {
                        title: qsTr("Gamma (%)")
                        from: 50
                        to: 200
                        stepSize: 1
                        value: root.preferences.gamma * 100
                        onMoved: value => DisplayColor.setPreference("gamma", value / 100)
                    }
                    SettingsSlider {
                        title: qsTr("Contrast (%)")
                        from: 50
                        to: 200
                        stepSize: 1
                        value: root.preferences.contrast * 100
                        onMoved: value => DisplayColor.setPreference("contrast", value / 100)
                    }
                    SettingsSlider {
                        title: qsTr("Software dimming (%)")
                        from: 25
                        to: 100
                        stepSize: 1
                        value: root.preferences.dimming * 100
                        onMoved: value => DisplayColor.setDimming(value / 100)
                    }
                }
            }
            SettingsListPage {
                id: eyePage
                active: root.showingEyeComfort
                anchors.fill: parent
                master: SettingMasterSwitch {
                    id: masterSwitch
                    title: qsTr("Eye comfort")
                    enabled: DisplayColor.ready
                    checked: root.preferences.nightEnabled
                    onToggled: value => DisplayColor.setPreference("nightEnabled", value)
                }
                SettingsListGroup {

                    Layout.fillWidth: true
                    SettingsSlider {
                        title: root.preferences.mode === "fixed" ? qsTr("All-day temperature (K)") : qsTr(
                                                                       "Night temperature (K)")
                        from: Schedule.minimumTemperature
                        to: Schedule.maximumTemperature
                        stepSize: 100
                        value: root.preferences.nightTemperature
                        onMoved: value => DisplayColor.setPreference("nightTemperature", value)
                    }
                }
                SettingsListGroup {
                    id: searchSection1
                    Layout.fillWidth: true
                    title: searchAnchor1.title
                    SettingsSearchAnchor {
                        id: searchAnchor1
                        registerAnchor: root.searchAnchorsEnabled
                        target: root.showSchedule ? searchSection1 : masterSwitch
                        declaration:
                            '{"id":"general.displays.gamma.section.schedule","route":"general.displays.gamma","title":"Schedule","context":"GammaControlPage","icon":"brightness_6","aliases":[]}'
                    }
                    SettingsChoice {
                        Layout.fillWidth: true
                        title: qsTr("Automatic control")
                        options: [
                            {
                                value: "fixed",
                                label: qsTr("Off")
                            },
                            {
                                value: "time",
                                label: qsTr("Time")
                            },
                            {
                                value: "location",
                                label: qsTr("Sunrise and sunset")
                            }
                        ]
                        value: root.preferences.mode
                        onAccepted: value => DisplayColor.setPreference("mode", value)
                    }
                    CollapseArea {
                        expanded: root.preferences.mode === "time"
                        SettingsTimeRow {
                            title: qsTr("Night starts")
                            inlineEditor: root.searchAnchorsEnabled
                            timeText: root.timeText(root.preferences.start)
                            onEdited: value => root.setTime("start", value)
                        }
                        SettingsTimeRow {
                            title: qsTr("Day starts")
                            inlineEditor: root.searchAnchorsEnabled
                            timeText: root.timeText(root.preferences.end)
                            onEdited: value => root.setTime("end", value)
                        }
                    }

                    CollapseArea {
                        expanded: root.preferences.mode === "location"
                        Repeater {
                            model: ["latitude", "longitude"]
                            DisplayNumberSlider {
                                required property string modelData
                                title: modelData === "latitude" ? qsTr("Latitude (°)") : qsTr("Longitude (°)")
                                from: -to
                                to: modelData === "latitude" ? 90 : 180
                                stepSize: 0.0001
                                precision: 6
                                nullable: true
                                inlineEditor: root.searchAnchorsEnabled
                                value: root.preferences[modelData]
                                onMoved: value => DisplayColor.setPreference(modelData, value)
                            }
                        }
                        SettingsToggle {
                            title: qsTr("Automatic IP location")
                            checked: root.preferences.useIP
                            onToggled: value => DisplayColor.setPreference("useIP", value)
                        }
                        CollapseArea {
                            expanded: root.preferences.useIP
                            SettingsRow {
                                Layout.fillWidth: true
                                title: qsTr("Refresh location")
                                enabled: !DisplayColor.locating
                                iconName: "refresh"
                                interactive: true
                                onClicked: DisplayColor.locate()
                                trailing: InlineBusyIndicator {
                                    busy: DisplayColor.locating
                                }
                            }
                        }
                        SettingsRow {
                            Layout.fillWidth: true
                            title: qsTr("Use weather location")
                            enabled: DisplayColor.ready && WeatherPlugin.hasValidData
                            iconName: "location_on"
                            interactive: true
                            onClicked: DisplayColor.useWeatherLocation()
                        }
                    }
                    InlineStatusBanner {
                        Layout.fillWidth: true
                        visible: root.preferences.mode === "location" && DisplayColor.locationError !== ""
                        message: DisplayColor.locationError
                    }
                    CollapseArea {
                        expanded: root.preferences.mode !== "fixed"
                        SettingsSlider {
                            title: qsTr("Day temperature (K)")
                            from: Schedule.minimumTemperature
                            to: Schedule.maximumTemperature
                            stepSize: 100
                            value: root.preferences.dayTemperature
                            onMoved: value => DisplayColor.setPreference("dayTemperature", value)
                        }
                        SettingsSlider {
                            title: qsTr("Transition duration (min)")
                            from: 0
                            to: 180
                            stepSize: 1
                            value: root.preferences.transition
                            onMoved: value => DisplayColor.setPreference("transition", value)
                        }
                    }
                    InlineStatusBanner {
                        Layout.fillWidth: true
                        visible: DisplayColor.scheduleWarning !== ""
                        message: DisplayColor.scheduleWarning
                    }
                }

                CollapseArea {
                    expanded: root.preferences.mode !== "fixed"
                    SettingsListGroup {
                        id: searchSection2
                        Layout.fillWidth: true
                        title: searchAnchor2.title
                        SettingsSearchAnchor {
                            id: searchAnchor2
                            registerAnchor: root.searchAnchorsEnabled
                            target: !root.showSchedule ? masterSwitch : root.preferences.mode === "fixed" ? searchSection1 :
                                                                                                            searchSection2

                            declaration:
                                '{"id":"general.displays.gamma.section.current-status","route":"general.displays.gamma","title":"Current status","context":"GammaControlPage","icon":"brightness_6","aliases":[]}'
                        }
                        SettingsValue {
                            Layout.fillWidth: true
                            visible: true
                            title: qsTr("Scheduled temperature")
                            value: qsTr("%1 K").arg(DisplayColor.schedule.temperature)
                        }
                        SettingsValue {
                            Layout.fillWidth: true
                            visible: true
                            title: qsTr("Period")
                            value: {
                                const period = DisplayColor.schedule.period === "day" ? qsTr("Daytime") : qsTr(
                                                                                            "Nighttime");
                                return DisplayColor.schedule.transitioning ? [period, qsTr(
                                                                                  "Transitioning")].join(
                                                                                 "\n") : period;
                            }
                        }
                        SettingsValue {
                            Layout.fillWidth: true
                            visible: DisplayColor.schedule.next > 0
                            title: DisplayColor.schedule.transitioning ? qsTr("Transition ends") : qsTr(
                                                                             "Next transition")
                            value: Qt.formatDateTime(new Date(DisplayColor.schedule.next), "ddd hh:mm")
                        }
                    }
                }
            }
        }
        InlineStatusBanner {

            Layout.fillWidth: true
            readonly property var failedOutputs: DisplayColor.outputs.filter(o => o.state === "failed"
                                                                                  || o.state
                                                                                  === "unavailable")
            visible: DisplayColor.available && failedOutputs.length > 0
            tone: "error"
            message: qsTr("Gamma control unavailable: %1").arg(failedOutputs.map(o => o.name).join(", "))
        }
    }
}

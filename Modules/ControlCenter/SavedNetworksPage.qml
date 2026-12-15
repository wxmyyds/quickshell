pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    property bool populated: false
    signal detailRequested(var target)

    readonly property var profiles: {
        if (!populated)
            return [];
        const scanned = NetworkService.savedWifiProfiles;
        const merged = WifiProfiles.records.map(record => scanned.find(p => p.uuid === record.uuid)
                                                          || record);
        for (const profile of scanned) {
            if (!merged.some(p => p.uuid === profile.uuid))
                merged.push(profile);
        }
        return merged.sort((a, b) => a.name.localeCompare(b.name));
    }
    banner: InlineStatusBanner {
        visible: !!message
        message: WifiProfiles.errorMessage
        tone: "error"
    }
    SettingsListGroup {
        title: qsTr("Saved networks")
        SettingsRow {
            Layout.fillWidth: true
            visible: !WifiProfiles.refreshing && !WifiProfiles.errorMessage && root.profiles.length === 0
            title: qsTr("No saved networks")
            iconName: "bookmark_border"
        }
        Repeater {
            model: root.profiles
            NetworkWifiRow {
                required property int index
                required property var modelData
                network: modelData
                segmentIndex: index
                segmentCount: root.profiles.length
                onClicked: root.detailRequested(modelData)
            }
        }
    }
}

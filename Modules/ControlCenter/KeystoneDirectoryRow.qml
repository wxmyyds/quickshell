pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsRow {
    id: root

    required property string settingKey
    signal saveRequested(string key, string value, Item field)
    signal browseRequested(string key, Item field)

    Layout.fillWidth: true
    trailing: RowLayout {
        spacing: Metrics.spacingXS

        SettingsInlineField {
            id: field
            readonly property string settingTitle: root.title

            Layout.preferredWidth: Math.min(220, root.width * 0.44)
            Accessible.name: root.title
            text: UiPreferences[root.settingKey]
            onEditingFinished: root.saveRequested(root.settingKey, text, field)
        }

        IconButton {
            iconName: "folder_open"
            accessibleName: qsTr("Choose folder")
            tooltipText: accessibleName
            onClicked: root.browseRequested(root.settingKey, field)
        }
    }
}

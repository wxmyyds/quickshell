pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

SettingsRow {
    id: root

    required property string zone
    required property BarLayoutDragCoordinator coordinator
    readonly property alias field: selector
    readonly property bool horizontal: PersonalizationConfig.keystonePosition === "top"
                                       || PersonalizationConfig.keystonePosition === "bottom"

    Layout.fillWidth: true
    title: zone === "leading" ? (horizontal ? qsTr("Left") : qsTr("Top")) : (horizontal ? qsTr("Right") : qsTr(
                                                                                              "Bottom"))

    trailing: SortableMultiSelectField {
        id: selector

        Layout.minimumWidth: 0
        Layout.preferredWidth: Math.min(240, root.width * 0.65)
        fieldHeight: 36
        Accessible.name: root.title
        zone: root.zone
        dragCoordinator: root.coordinator
        values: root.zone === "leading" ? PersonalizationConfig.keystoneFullLeading :
                                          PersonalizationConfig.keystoneFullTrailing
        options: PersonalizationConfig.keystoneFullItemOptions
        onToggled: itemId => PersonalizationConfig.toggleKeystoneFullItem(itemId, root.zone)
        onRemoved: itemId => PersonalizationConfig.removeKeystoneFullItem(itemId)
    }
}

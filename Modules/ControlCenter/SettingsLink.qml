pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

SettingsRow {
    id: root
    Layout.fillWidth: true
    opacity: enabled ? 1 : 0.38
    property string stateText: ""
    interactive: enabled
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.onPressAction: if (enabled)
                                  clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    trailing: RowLayout {
        spacing: Metrics.spacingS
        Text {
            visible: root.stateText !== ""
            Layout.maximumWidth: root.width * 0.45
            text: root.stateText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Appearance.colors.colOnSurfaceVariant
            font.family: Fonts.ui
            font.pixelSize: Typography.bodyMedium.pixelSize
            font.weight: Font.Medium
        }
        MaterialSymbol {
            opacity: root.enabled ? 1 : 0
            text: "chevron_right"
            iconSize: Appearance.list.trailingIconSize
            fill: 1
            color: Appearance.colors.colOnSurfaceVariant
        }
    }
}

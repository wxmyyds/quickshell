pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

SettingsRow {
    id: root

    property bool navigation: false
    property bool busy: false

    Layout.fillWidth: true
    interactive: enabled && !busy
    activeFocusOnTab: interactive
    Accessible.role: interactive ? Accessible.Button : Accessible.StaticText
    Accessible.name: title
    Accessible.description: supportingText
    Accessible.onPressAction: if (interactive)
                                  clicked()
    Keys.onReturnPressed: if (interactive)
                              clicked()
    Keys.onSpacePressed: if (interactive)
                             clicked()

    leading: busy ? spinner : null
    Component {
        id: spinner
        InlineBusyIndicator {
            busy: true
        }
    }
    trailing: MaterialSymbol {
        visible: root.navigation && root.interactive
        text: "chevron_right"
        iconSize: Appearance.list.trailingIconSize
        fill: 1
        color: Appearance.colors.colOnSurfaceVariant
    }
}

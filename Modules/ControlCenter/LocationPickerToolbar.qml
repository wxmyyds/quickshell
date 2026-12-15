import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

Rectangle {
    id: root
    property bool expanded: false
    signal centerRequested
    signal restoreRequested
    signal resizeRequested
    implicitWidth: actions.implicitWidth + Metrics.spacingS
    implicitHeight: actions.implicitHeight + Metrics.spacingS
    radius: Appearance.rounding.full
    color: Appearance.colors.colSurfaceContainerHigh
    RowLayout {
        id: actions
        anchors.centerIn: parent
        spacing: 0
        IconButton {
            iconName: "my_location"
            accessibleName: qsTranslate("LocationPicker", "Center current marker")
            onClicked: root.centerRequested()
        }
        IconButton {
            iconName: "restore"
            accessibleName: qsTranslate("LocationPicker", "Return to saved location and initial view")
            onClicked: root.restoreRequested()
        }
        IconButton {
            iconName: root.expanded ? "close" : "open_in_full"
            accessibleName: root.expanded ? qsTranslate("LocationPickerWindow", "Close") : qsTranslate(
                                                "LocationPicker", "Expand map")
            onClicked: root.resizeRequested()
        }
    }
}

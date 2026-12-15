import QtQuick
import qs.Common
import qs.Widgets.common

WifiDeviceRow {
    id: root
    property bool separateDetails: false
    signal detailsRequested
    trailing: IconButton {
        iconName: "chevron_right"
        accessibleName: qsTranslate("NetworkPage", "Connection settings")
        iconSize: Appearance.list.trailingIconSize
        visible: root.interactive
        onClicked: root.separateDetails ? root.detailsRequested() : root.clicked()
    }
}

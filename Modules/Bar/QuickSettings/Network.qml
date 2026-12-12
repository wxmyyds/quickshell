import QtQuick
import qs.Services
import qs.Common
import qs.Components
import qs.Widgets.common
import "../../../Common/functions/SystemFormat.js" as Format

BarLabelButton {
    id: root

    property var screen: null
    readonly property bool active: WidgetState.quickSettingsOpen && WidgetState.quickSettingsView
                                   === "network"
    tooltipText: NetworkService.connected ? ((NetworkService.activeConnection || qsTr("Network connected"))
                                             + qsTr("\nNetwork")) : qsTr("Network disconnected\nNetwork")
    readonly property string networkIcon: Format.networkIcon(NetworkService.connected,
                                                             NetworkService.wiredConnected,
                                                             NetworkService.signalStrength)

    function toggleNetworkView() {
        if (root.screen && root.screen.name)
            WidgetState.quickSettingsScreenName = root.screen.name;

        if (root.active) {
            WidgetState.quickSettingsOpen = false;
        } else {
            WidgetState.quickSettingsView = "network";
            WidgetState.quickSettingsOpen = true;
        }
    }

    iconName: root.networkIcon
    iconFill: 1
    label: NetworkService.connected ? NetworkService.activeConnection : ""
    showLabel: PersonalizationConfig.barShowNames
    selected: root.active
    onClicked: root.toggleNetworkView()
}

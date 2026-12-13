import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

SliderRow {
    id: root

    property string iconSource: ""
    property real volume: 0
    property bool muted: false
    property bool available: true
    property bool showMuteButton: false
    readonly property string mutedIconName: root.iconName === "mic" ? "mic_off" : "volume_off"

    signal volumeMoved(real volume)
    signal muteRequested

    displayedIconName: root.muted ? root.mutedIconName : (root.iconName.length > 0 ? root.iconName :
                                                                                     "volume_up")
    opacity: root.available ? 1 : 0.45

    trailing: IconButton {
        visible: root.showMuteButton
        enabled: root.available
        selected: root.muted
        iconName: "volume_off"
        iconSize: 20
        iconFill: root.muted ? 1 : 0
        iconColor: Appearance.colors.colOnLayer2
        selectedIconColor: Appearance.colors.colPrimary
        selectedContainerColor: Appearance.colors.colLayer2Hover
        accessibleName: root.muted ? qsTr("Unmute %1").arg(root.title) : qsTr("Mute %1").arg(root.title)
        tooltipText: root.muted ? qsTr("Unmute") : qsTr("Mute")
        hoverStateLayerColor: Appearance.colors.colLayer2Hover
        pressedStateLayerColor: Appearance.colors.colLayer2Active
        onClicked: root.muteRequested()
    }

    QuickMaterialSlider {
        id: volumeControl

        Layout.fillWidth: true
        enabled: root.available
        materialSymbol: root.muted ? root.mutedIconName : root.iconName
        percentText: root.muted ? qsTr("Mute") : Math.round(value * 100) + "%"
        tooltipContent: Math.round(value * 100) + "%"
        Accessible.name: qsTr("%1 volume").arg(root.title)

        Binding {
            target: volumeControl
            property: "value"
            value: Math.max(0, Math.min(1, root.volume))
            when: !volumeControl.pressed
        }

        onMoved: root.volumeMoved(value)
    }
}

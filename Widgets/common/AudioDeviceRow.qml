pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.audio

ColumnLayout {
    id: root

    required property var node
    required property bool output
    required property string volumeTitle
    readonly property bool current: output ? Volume.isDefaultOutput(node) : Volume.isDefaultInput(node)
    Layout.fillWidth: true
    spacing: Appearance.list.gap

    DeviceRow {
        id: device
        title: Volume.nodeDisplayName(root.node)
        supportingText: Volume.nodeSupportingText(root.node)
        iconName: Volume.nodeIconName(root.node)
        enabled: Volume.ready && !!root.node?.audio
        interactive: enabled && !root.current
        segmentIndex: 0
        segmentCount: root.current ? 1 : 2
        onClicked: root.output ? Volume.setDefaultOutput(root.node) : Volume.setDefaultInput(root.node)
        trailing: MaterialSymbol {
            visible: root.current
            text: "check"
            iconSize: Appearance.list.trailingIconSize
            color: Appearance.colors.colPrimary
        }
    }
    CollapseArea {
        expanded: !root.current
        VolumeSlider {
            available: device.enabled
            segmentIndex: 1
            segmentCount: 2
            title: root.volumeTitle
            iconName: device.iconName
            volume: Volume.nodeVolume(root.node)
            muted: Volume.nodeMuted(root.node)
            showMuteButton: true
            onVolumeMoved: value => Volume.setNodeVolume(root.node, value)
            onMuteRequested: Volume.toggleNodeMute(root.node)
        }
    }
}

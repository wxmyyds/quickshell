pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import qs.Widgets.audio

StyledFlickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + Metrics.pageMargin * 2
    ColumnLayout {
        id: column
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Metrics.pageMargin
        spacing: Metrics.spacingL
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: message.length > 0
            tone: Volume.lastError ? "error" : "info"
            message: Volume.lastError || (!Volume.ready ? qsTranslate("AudioContent",
                                                                      "Connecting to the PipeWire audio service") :
                                                          "")
        }
        Repeater {
            model: 2
            delegate: SettingsSection {
                id: audio
                required property int index
                readonly property bool output: index === 0
                readonly property var devices: output ? Volume.outputDevices : Volume.inputDevices
                readonly property var current: output ? Volume.sink : Volume.source
                Layout.fillWidth: true
                title: output ? qsTr("Output") : qsTr("Input")
                contentSpacing: Appearance.list.gap
                SettingsRow {
                    Layout.fillWidth: true
                    title: audio.output ? qsTr("Output devices") : qsTr("Input devices")
                    enabled: Volume.ready && audio.devices.length > 0
                    opacity: enabled ? 1 : 0.38
                    trailing: SearchSelectMenuField {
                        Layout.preferredWidth: Math.min(320, audio.width * 0.5)
                        options: audio.devices.map(node => ({
                            value: Volume.nodeId(node),
                            label: Volume.nodeDisplayName(node)
                        }))
                        value: Volume.nodeId(audio.current)
                        placeholder: qsTr("Currently unavailable")
                        closeOnAccept: true
                        Accessible.name: audio.title
                        onAccepted: id => {
                            const device = audio.devices.find(node => Volume.nodeId(node) === id);
                            if (audio.output)
                                Volume.setDefaultOutput(device);
                            else
                                Volume.setDefaultInput(device);
                        }
                    }
                }
                VolumeSlider {
                    Layout.fillWidth: true
                    title: qsTr("Volume")
                    iconName: audio.output ? "volume_up" : "mic"
                    available: audio.output ? Volume.outputAvailable : Volume.inputAvailable
                    volume: audio.output ? Volume.sinkVolume : Volume.sourceVolume
                    muted: audio.output ? Volume.sinkMuted : Volume.sourceMuted
                    showMuteButton: true
                    onVolumeMoved: value => audio.output ? Volume.setSinkVolume(value) :
                                                           Volume.setSourceVolume(value)
                    onMuteRequested: audio.output ? Volume.toggleSinkMute() : Volume.toggleSourceMute()
                }
            }
        }
        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("Vibration")
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Vibrate on notifications")
                supportingText: qsTr("Currently unavailable")
                enabled: false
                opacity: 0.38
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

SettingsListPage {
    banner: InlineStatusBanner {
        visible: message.length > 0
        tone: Volume.lastError ? "error" : "info"
        message: Volume.lastError || (!Volume.ready ? qsTranslate("AudioContent",
                                                                  "Connecting to the PipeWire audio service") :
                                                      "")
    }
    Repeater {
        model: 2
        delegate: SettingsListGroup {
            id: audio
            required property int index
            readonly property bool output: index === 0
            readonly property var devices: output ? Volume.outputDevices : Volume.inputDevices
            readonly property bool available: output ? Volume.outputAvailable : Volume.inputAvailable
            title: output ? qsTr("Output") : qsTr("Input")
            SettingsChoice {
                title: audio.output ? qsTr("Output devices") : qsTr("Input devices")
                enabled: Volume.ready && audio.devices.length > 0
                options: audio.devices.map(node => ({
                    value: Volume.nodeId(node),
                    label: Volume.nodeDisplayName(node)
                }))
                value: Volume.nodeId(audio.output ? Volume.sink : Volume.source)
                placeholder: qsTr("Currently unavailable")
                onAccepted: id => {
                    const node = audio.devices.find(item => Volume.nodeId(item) === id);
                    if (!node)
                        return;
                    if (audio.output)
                        Volume.setDefaultOutput(node);
                    else
                        Volume.setDefaultInput(node);
                }
            }
            SettingsSlider {
                title: qsTr("Volume")
                from: 0
                to: 100
                stepSize: 1
                enabled: audio.available
                value: Math.round((audio.output ? Volume.sinkVolume : Volume.sourceVolume) * 100)
                onMoved: value => audio.output ? Volume.setSinkVolume(value / 100) : Volume.setSourceVolume(
                                                     value / 100)
            }
            SettingsToggle {
                title: qsTr("Mute")
                enabled: audio.available
                checked: audio.output ? Volume.sinkMuted : Volume.sourceMuted
                onToggled: if (audio.output)
                               Volume.toggleSinkMute()
                           else
                               Volume.toggleSourceMute()
            }
        }
    }
    SettingsListGroup {
        title: qsTr("Vibration")
        SettingsToggle {
            title: qsTr("Vibrate on notifications")
            supportingText: qsTr("Currently unavailable")
            enabled: false
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.audio
import qs.Widgets.common

WidgetPanel {
    id: root

    property bool foreground: false
    readonly property string stateMessage: {
        if (Volume.lastError.length > 0)
            return Volume.lastError;
        if (!Volume.ready)
            return qsTr("Connecting to the PipeWire audio service");
        if (Volume.inputDevices.length === 0 && !Volume.inputAvailable)
            return qsTr("No microphone devices detected");
        return "";
    }

    title: qsTr("Microphone")
    icon: "mic"
    showBackButton: true
    backAction: () => WidgetState.quickSettingsView = "settings"

    headerTools: IconButton {
        controlSize: 40
        iconName: "open_in_new"
        iconSize: 20
        iconColor: Appearance.colors.colOnLayer2
        accessibleName: qsTr("Open advanced sound settings")
        hoverStateLayerColor: Appearance.colors.colLayer2Hover
        pressedStateLayerColor: Appearance.colors.colLayer2Active
        onClicked: {
            WidgetState.closeAllPopups();
            Volume.openMixer();
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Metrics.spacingL

        SidebarFlickable {
            id: sidebarScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: content.implicitHeight + sidebarScroll.contentTopInset

            ColumnLayout {
                id: content
                y: sidebarScroll.contentTopInset
                width: parent.width
                spacing: Metrics.spacingL
                CollapseArea {
                    expanded: root.stateMessage.length > 0
                    spacing: Metrics.spacingL
                    InlineStatusBanner {
                        Layout.topMargin: sidebarScroll.gapFor(0, 1)
                        Layout.fillWidth: true
                        tone: Volume.lastError.length > 0 ? "error" : "info"
                        message: root.stateMessage
                    }
                }

                CollapseArea {
                    expanded: Volume.ready && Volume.inputAvailable
                    spacing: Metrics.spacingL
                    SidebarSection {
                        Layout.topMargin: sidebarScroll.gapFor(1, 1)
                        title: qsTr("Input")

                        VolumeSlider {
                            Layout.fillWidth: true
                            title: Volume.sourceName || qsTr("Default input")
                            supportingText: Volume.nodeSupportingText(Volume.source)
                            iconName: Volume.nodeIconName(Volume.source)
                            volume: Volume.sourceVolume
                            muted: Volume.sourceMuted
                            available: Volume.ready && !!Volume.source?.audio
                            showMuteButton: true
                            onVolumeMoved: value => Volume.setSourceVolume(value)
                            onMuteRequested: Volume.toggleSourceMute()
                        }
                    }
                }

                CollapseArea {
                    expanded: Volume.ready && Volume.inputDevices.length > 0
                    spacing: Metrics.spacingL
                    SidebarSection {
                        Layout.topMargin: sidebarScroll.gapFor(2, 1)
                        title: qsTr("Input devices")

                        Repeater {
                            model: Volume.inputDevices

                            AudioDeviceRow {
                                required property var modelData
                                node: modelData
                                output: false
                                volumeTitle: qsTr("Volume")
                            }
                        }
                    }
                }
            }
        }
    }
}

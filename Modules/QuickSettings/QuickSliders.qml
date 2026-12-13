import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SegmentedColumn {
    id: root

    readonly property real gammaCutoff: 0.3
    property var screen: null
    property bool detailed: false
    property real pullExpansion: 0
    readonly property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    readonly property real brightnessValue: brightnessMonitor ? brightnessMonitor.brightness :
                                                                Brightness.brightnessValue
    readonly property real sliderSpacing: Appearance.rounding.seam + pullExpansion

    Layout.fillWidth: true
    itemSpacing: sliderSpacing

    SliderRow {
        Layout.fillWidth: true
        iconName: "light_mode"
        title: root.detailed ? qsTr("Brightness") : ""
        supportingText: root.detailed && root.screen ? root.screen.name : ""

        QuickMaterialSlider {
            Accessible.name: qsTr("Brightness")
            materialSymbol: "light_mode"
            secondaryMaterialSymbol: "wb_twilight"
            secondaryIconLocation: root.gammaCutoff
            stopIndicatorValues: (DisplayColor.dimming * 100) !== 100 && root.brightnessValue > 0 ? [root.gammaCutoff
                                                                                                     + root.brightnessValue
                                                                                                     * (1 - root.gammaCutoff)] :
                                                                                                    []
            value: (DisplayColor.dimming * 100) === 100 ? root.gammaCutoff + root.brightnessValue * (1
                                                                                                     - root.gammaCutoff) :
                                                          ((DisplayColor.dimming * 100) - (
                                                               DisplayColor.dimmingLowerLimit * 100)) / (100
                                                                                                         - (DisplayColor.dimmingLowerLimit
                                                                                                            * 100)) * root.gammaCutoff
            percentText: (DisplayColor.dimming * 100) === 100 ? `${Math.round(root.brightnessValue * 100)}%` :
                                                                `${Math.round(DisplayColor.dimming * 100)}%`
            tooltipContent: (DisplayColor.dimming * 100) === 100 ? `${Math.round(root.brightnessValue * 100)}%` :
                                                                   qsTr("Software dimming: %1%").arg(
                                                                       Math.round(DisplayColor.dimming * 100))
            onMoved: {
                if (value >= root.gammaCutoff) {
                    Brightness.setBrightnessForScreen(root.screen, (value - root.gammaCutoff) / (1
                                                                                                 - root.gammaCutoff));
                    if ((DisplayColor.dimming * 100) !== 100)
                        DisplayColor.setDimming(1);
                } else {
                    if (root.brightnessValue > 0)
                        Brightness.setBrightnessForScreen(root.screen, 0, true);
                    DisplayColor.setDimming(value / root.gammaCutoff * (1 - DisplayColor.dimmingLowerLimit)
                                            + DisplayColor.dimmingLowerLimit);
                }
            }
        }
    }

    SliderRow {
        Layout.fillWidth: true
        iconName: Volume.sinkMuted ? "volume_off" : "volume_up"
        title: root.detailed ? qsTr("Sound") : ""
        supportingText: root.detailed ? Volume.sinkName : ""

        QuickMaterialSlider {
            Accessible.name: qsTr("Sound")
            enabled: Volume.outputAvailable
            materialSymbol: Volume.sinkMuted ? "volume_off" : "volume_up"
            value: Volume.sinkVolume
            percentText: Volume.sinkMuted ? qsTr("Muted") : Math.round(value * 100) + "%"
            onMoved: Volume.setSinkVolume(value)
        }
    }

    SliderRow {
        Layout.fillWidth: true
        iconName: Volume.sourceMuted ? "mic_off" : "mic"
        title: root.detailed ? qsTr("Microphone") : ""
        supportingText: root.detailed ? Volume.sourceName : ""

        QuickMaterialSlider {
            Accessible.name: qsTr("Microphone")
            enabled: Volume.inputAvailable
            materialSymbol: Volume.sourceMuted ? "mic_off" : "mic"
            value: Volume.sourceVolume
            percentText: Volume.sourceMuted ? qsTr("Muted") : Math.round(value * 100) + "%"
            onMoved: Volume.setSourceVolume(value)
        }
    }
}

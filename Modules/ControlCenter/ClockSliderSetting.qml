pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

SliderRow {
    id: root

    property string axisTag: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 1
    property bool discrete: false
    property int valueDecimals: 0
    property string suffix: ""

    signal moved(real value)
    signal committed(real value)

    Layout.fillWidth: true
    trailing: Text {
        text: slider.tooltipContent
        color: Appearance.colors.colOnSurfaceVariant
        font.family: Fonts.numeric
        font.pixelSize: Typography.bodyMedium.pixelSize
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
    }

    MaterialSplitSlider {
        id: slider

        Layout.fillWidth: true
        configuration: MaterialSplitSlider.Configuration.S
        Accessible.name: root.title
        Accessible.description: root.axisTag
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        tooltipContent: Number(value).toFixed(root.valueDecimals) + root.suffix
        stopIndicatorValues: {
            if (!root.discrete || stepSize <= 0)
                return [to];
            const ticks = [];
            for (let i = 0; i <= Math.round((to - from) / stepSize); ++i)
                ticks.push(from + i * stepSize);
            return ticks;
        }

        // Drag updates are live; persist on release, or immediately for a non-drag edit.
        onMoved: {
            root.moved(value);
            if (!pressed)
                root.committed(value);
        }
        onPressedChanged: if (!pressed)
                              root.committed(value)
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

SliderRow {
    id: root
    Layout.fillWidth: true
    opacity: enabled ? 1 : 0.38
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias value: slider.value
    property int precision: 0
    signal moved(real value)
    signal committed(real value)
    trailing: Text {
        text: Number(slider.value).toFixed(root.precision)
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
        tooltipContent: Number(value).toFixed(root.precision)
        onMoved: {
            root.moved(value);
            if (!pressed)
                root.committed(value);
        }
        onPressedChanged: if (!pressed)
                              root.committed(value)
        Accessible.name: root.title
    }
}

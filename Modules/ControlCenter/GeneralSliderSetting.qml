import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

SliderRow {
    id: root

    property string description: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 1
    property string suffix: ""

    signal moved(real value)

    supportingText: root.description
    opacity: enabled ? 1 : 0.45

    trailing: Text {
        Layout.alignment: Qt.AlignVCenter
        text: Math.round(root.value) + root.suffix
        color: Appearance.colors.colOnSurfaceVariant
        font.family: Fonts.numeric
        font.pixelSize: Typography.bodyMedium.pixelSize
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
    }

    MaterialSlider {
        Layout.fillWidth: true
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        enabled: root.enabled
        accessibleName: root.title
        valueFormatter: sliderValue => {
            return Math.round(sliderValue).toString() + root.suffix;
        }
        onMoved: root.moved(Math.round(value))
    }
}

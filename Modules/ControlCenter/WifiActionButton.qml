import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

// Material Web Unofficial md-button, medium filled (label only).
RippleButton {
    id: root

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: Metrics.controlHeightXL
    implicitWidth: label.implicitWidth + 2 * Metrics.spacingXL
    horizontalPadding: Math.max(0, Math.min(Metrics.spacingXL, (width - label.implicitWidth) / 2))
    verticalPadding: 0
    opacity: 1
    buttonRadius: down ? Appearance.rounding.small : height / 2
    containerColor: enabled ? Appearance.colors.colPrimary : Appearance.applyAlpha(
                                  Appearance.colors.colOnSurface, 0.10)
    stateLayerColor: Appearance.colors.colOnPrimary
    hoverStateLayerOpacity: Appearance.interaction.hoverStateLayerOpacity
    focusStateLayerOpacity: Appearance.interaction.focusStateLayerOpacity
    stateLayerEnabled: enabled && !down
    backgroundContent: Rectangle {
        anchors.fill: parent
        radius: root.buttonEffectiveRadius
        color: root.stateLayerColor
        opacity: root.down ? 0.10 : 0
    }
    rippleColor: Appearance.colors.colOnPrimary

    Behavior on buttonRadius {
        NumberAnimation {
            duration: Appearance.animation.expressiveFastSpatial.duration
            easing.type: Appearance.animation.expressiveFastSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
        }
    }
    StyledRectangularShadow {
        target: parent
        z: -2
        radius: root.buttonEffectiveRadius
        shadowOffset: Qt.vector2d(0, 1)
        shadowBlur: 2
        shadowSpread: 0
        shadowColor: Appearance.colors.colShadow
        opacity: root.enabled && root.pointerHovered && !root.down ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.interaction.stateLayerTransitionDuration
            }
        }
    }
    contentItem: Text {
        id: label
        text: root.text
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Typography.titleMedium.family
        font.pixelSize: Typography.titleMedium.pixelSize
        font.weight: Typography.titleMedium.weight
        color: root.enabled ? Appearance.colors.colOnPrimary : Appearance.applyAlpha(
                                  Appearance.colors.colOnSurfaceVariant, 0.38)
        wrapMode: Text.Wrap
        maximumLineCount: 2
    }
}

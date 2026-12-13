import QtQuick
import QtQuick.Effects
import qs.Common

RectangularShadow {
    required property var target

    anchors.fill: target
    radius: target.radius
    blur: Appearance.elevation.blur
    offset: Appearance.elevation.lowOffset
    spread: Appearance.elevation.spread
    color: Appearance.colors.colShadow
    cached: true
}

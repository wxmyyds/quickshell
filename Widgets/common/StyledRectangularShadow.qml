import QtQuick
import QtQuick.Effects
import qs.Common

RectangularShadow {
    required property var target

    // Defaults keep the existing generic elevation for non-menu call sites.
    // Menu surfaces override these with Appearance.menu.* (M3 Level2).
    property real shadowBlur: Appearance.elevation.blur
    property real shadowSpread: Appearance.elevation.spread
    property vector2d shadowOffset: Appearance.elevation.lowOffset
    property color shadowColor: Appearance.colors.colShadow

    anchors.fill: target
    radius: target.radius
    blur: shadowBlur
    offset: shadowOffset
    spread: shadowSpread
    color: shadowColor
    cached: true
}

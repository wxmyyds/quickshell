import QtQuick
import qs.Common

// For in-place replacements (title, pagination, display layout), not live values.
NumberAnimation {
    property: "opacity"
    from: 0.3
    to: 1
    duration: Appearance.animation.expressiveFastEffects.duration
    easing.type: Appearance.animation.expressiveFastEffects.type
    easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
}

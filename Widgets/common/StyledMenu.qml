import QtQuick
import QtQuick.Controls
import qs.Common

Menu {
    id: root

    popupType: Popup.Item
    width: 240
    padding: 8
    margins: 8
    overlap: 0
    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    // MD3E menu surface: container role surfaceContainer, extraSmall (4dp)
    // outer corner, no outline border (KernelSU ExpressiveMenu contract).
    background: Rectangle {
        radius: Appearance.rounding.extraSmall
        color: Appearance.m3colors.m3surfaceContainer
    }

    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }

        NumberAnimation {
            property: "scale"
            from: 0.95
            to: 1
            duration: Appearance.animation.expressiveFastSpatial.duration
            easing.type: Appearance.animation.expressiveFastSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Easing.InCubic
        }

        NumberAnimation {
            property: "scale"
            from: 1
            to: 0.95
            duration: Appearance.animation.expressiveFastSpatial.duration
            easing.type: Easing.InCubic
        }
    }
}

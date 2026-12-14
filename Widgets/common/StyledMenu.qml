import QtQuick
import QtQuick.Controls
import qs.Common

Menu {
    id: root

    popupType: Popup.Item
    width: 240
    // MD3E contract (androidx MenuDefaults / SegmentedMenuTokens): the popup
    // itself is chromeless; one DropdownMenuGroup is the visible surface —
    // surfaceContainerLow, 16dp outer corner, 2dp vertical group padding, and
    // no outline border.
    padding: Appearance.menu.groupVerticalPadding
    leftPadding: Appearance.menu.itemOuterMargin
    rightPadding: Appearance.menu.itemOuterMargin
    topPadding: Appearance.menu.groupVerticalPadding
    bottomPadding: Appearance.menu.groupVerticalPadding
    margins: 8
    overlap: 0
    modal: false
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    background: Item {
        StyledRectangularShadow {
            target: menuSurface
            opacity: menuSurface.opacity
            shadowBlur: Appearance.menu.shadowBlur
            shadowSpread: Appearance.menu.shadowSpread
            shadowOffset: Appearance.menu.shadowOffset
            shadowColor: Appearance.menu.shadowColor
        }

        Rectangle {
            id: menuSurface
            anchors.fill: parent
            radius: Appearance.menu.outerRadius
            color: Appearance.menu.surfaceColor
        }
    }

    // MD3E DropdownMenuPopup motion: FastSpatial scale (0.8 -> 1) with
    // FastEffects alpha (0 -> 1). Spring-derived menu timings live on
    // Appearance.menu so every popup opens and closes at the same speed.
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: Appearance.menu.openAlphaDuration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }

        NumberAnimation {
            property: "scale"
            from: 0.8
            to: 1
            duration: Appearance.menu.openScaleDuration
            easing.type: Appearance.animation.expressiveFastSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: Appearance.menu.closeAlphaDuration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }

        NumberAnimation {
            property: "scale"
            from: 1
            to: 0.8
            duration: Appearance.menu.closeScaleDuration
            easing.type: Appearance.animation.expressiveFastSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
        }
    }
}

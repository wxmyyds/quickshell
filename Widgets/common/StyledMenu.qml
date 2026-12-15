import QtQuick
import QtQuick.Controls
import qs.Common

Menu {
    id: root

    popupType: Popup.Item
    readonly property var rowGeometry: {
        let widest = 0;
        let first = null;
        let last = null;
        for (let i = 0; i < root.count; ++i) {
            const row = root.itemAt(i);
            if (!(row instanceof StyledMenuItem) || !row.included)
                continue;
            if (!first)
                first = row;
            last = row;
            widest = Math.max(widest, row.implicitWidth);
        }
        return {
            first,
            last,
            widest
        };
    }
    width: preferredMenuWidth
    readonly property real preferredMenuWidth: Math.min(Appearance.menu.maximumWidth, Math.max(
                                                            Appearance.menu.minimumWidth, Math.ceil(
                                                                rowGeometry.widest + leftPadding
                                                                + rightPadding)), parent?.Window.window
                                                        ? Math.max(0, parent.Window.window.width - margins
                                                                   * 2) : Infinity)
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

    background: MenuSurface {}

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

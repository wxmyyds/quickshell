pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property string title: ""
    property bool checked: false
    activeFocusOnTab: enabled
    Accessible.role: Accessible.CheckBox
    Accessible.name: root.title
    Accessible.checkable: true
    Accessible.checked: root.checked
    Accessible.onPressAction: root.activate()
    Keys.onSpacePressed: root.activate()
    Keys.onReturnPressed: root.activate()
    readonly property real horizontalOuterPadding: root.outerPaddingH
    readonly property real verticalOuterPadding: root.outerPaddingV
    // Outer padding around the card. Page-level usage keeps 0 horizontally (so
    // the card is as wide as the rows beneath it) and 16 vertically; a card used
    // as a list item inside a group sets both to 0 and lets the group spacing
    // provide the gap.
    property real outerPaddingH: 0
    property real outerPaddingV: 16

    signal toggled(bool value)

    implicitHeight: root.verticalOuterPadding * 2 + Math.max(72, card.implicitHeight)

    function activate() {
        if (!root.enabled) {
            return;
        }
        root.toggled(!root.checked);
    }

    Rectangle {
        id: card

        readonly property color checkedContainer: Appearance.colors.colPrimaryContainer
        readonly property color uncheckedContainer: BlurService.solidBackgroundColor(
                                                        Appearance.m3colors.m3surfaceContainerHigh)

        x: root.horizontalOuterPadding
        y: root.verticalOuterPadding
        width: root.width - root.horizontalOuterPadding * 2
        implicitHeight: Math.max(72, rowLayout.implicitHeight + 24)
        height: root.implicitHeight - root.verticalOuterPadding * 2
        radius: 35
        color: root.checked ? card.checkedContainer : card.uncheckedContainer
        opacity: root.enabled ? 1 : 0.38
        clip: true

        Behavior on color {
            ColorAnimation {
                duration: Appearance.animation.expressiveEffects.duration
                easing.type: Appearance.animation.expressiveEffects.type
                easing.bezierCurve: Appearance.animation.expressiveEffects.bezierCurve
            }
        }

        // Compose toggleable draws a state layer over the whole card.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.checked ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnSurface
            opacity: pointer.pressed ? Appearance.interaction.pressedStateLayerOpacity : root.activeFocus
                                       ? Appearance.interaction.focusStateLayerOpacity :
                                         pointer.containsMouse
                                         ? Appearance.interaction.hoverStateLayerOpacity : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Appearance.animation.expressiveFastEffects.duration
                    easing.type: Appearance.animation.expressiveFastEffects.type
                    easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                }
            }
        }

        RowLayout {
            id: rowLayout

            anchors {
                fill: parent
                leftMargin: 20
                rightMargin: 20
            }

            spacing: 0

            Text {
                Layout.fillWidth: true
                Layout.rightMargin: 16
                text: root.title
                color: root.checked ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnSurface
                font.family: Typography.titleMedium.family
                font.pixelSize: Typography.titleMedium.pixelSize
                // titleMediumEmphasized: same size as titleMedium, heavier weight.
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            StyledSwitch {
                Layout.alignment: Qt.AlignVCenter
                checked: root.checked
                // The card owns the click (as in the original toggleable row), so
                // the switch only renders state.
                focusPolicy: Qt.NoFocus
                Accessible.ignored: true
            }
        }

        // Same pattern as SettingsRow: a full-size MouseArea above the content
        // makes the whole card toggle once, so the Switch never gets its own
        // click and no double toggle can happen.
        MouseArea {
            id: pointer
            anchors.fill: parent
            enabled: root.enabled
            hoverEnabled: true
            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.activate()
        }
    }
}

import QtQuick
import qs.Common

Rectangle {
    id: root
    property bool first: false
    property bool last: false
    property bool selected: false
    property bool highlighted: false
    property bool pressed: false
    property bool grouped: false
    property color groupColor: Appearance.colors.colSurfaceContainer
    readonly property real outside: Appearance.menu.outerRadius - Appearance.menu.itemOuterMargin
    readonly property real inside: selected ? Appearance.menu.selectedItemRadius : Appearance.menu.itemRadius
    topLeftRadius: first ? outside : inside
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? outside : inside
    bottomRightRadius: bottomLeftRadius
    color: selected ? Appearance.menu.selectedContainerColor : pressed ? Appearance.menu.pressColor :
                                                                         highlighted
                                                                         ? Appearance.menu.hoverColor :
                                                                           grouped ? groupColor :
                                                                                     "transparent"
    Behavior on color {
        ColorAnimation {
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }
    }
    Rectangle {
        anchors.fill: parent
        topLeftRadius: parent.topLeftRadius
        topRightRadius: parent.topRightRadius
        bottomLeftRadius: parent.bottomLeftRadius
        bottomRightRadius: parent.bottomRightRadius
        color: Appearance.menu.selectedContentColor
        opacity: !root.selected ? 0 : root.pressed ? Appearance.interaction.pressedStateLayerOpacity :
                                                     root.highlighted
                                                     ? Appearance.interaction.hoverStateLayerOpacity : 0
    }
}

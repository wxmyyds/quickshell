import QtQuick
import qs.Common

Item {
    id: root
    property alias color: fill.color
    property real topRadius: Appearance.menu.outerRadius
    property real bottomRadius: Appearance.menu.outerRadius
    StyledRectangularShadow {
        target: fill
        shadowBlur: Appearance.menu.shadowBlur
        shadowSpread: Appearance.menu.shadowSpread
        shadowOffset: Appearance.menu.shadowOffset
        shadowColor: Appearance.menu.shadowColor
    }
    Rectangle {
        id: fill
        anchors.fill: parent
        radius: Appearance.menu.outerRadius
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
        color: Appearance.menu.surfaceColor
    }
}

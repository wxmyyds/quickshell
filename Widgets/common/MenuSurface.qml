import QtQuick
import qs.Common

Item {
    id: root
    property alias color: fill.color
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
        color: Appearance.menu.surfaceColor
    }
}

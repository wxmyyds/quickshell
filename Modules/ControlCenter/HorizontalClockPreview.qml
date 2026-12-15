import QtQuick
import qs.Common
import qs.Modules.Keystone.ClockContent

Item {
    id: root

    readonly property int h0: clock.h0
    readonly property int h1: clock.h1
    readonly property int m0: clock.m0
    readonly property int m1: clock.m1
    readonly property string periodLead: clock.periodLead
    implicitHeight: Metrics.controlHeightL

    Rectangle {
        anchors.centerIn: parent
        width: clock.restingLength
        height: 42
        scale: Math.min(1, root.width / width)
        radius: Appearance.rounding.full
        color: Appearance.colors.colLayer0
        ClockContent {
            id: clock
            anchors.fill: parent
        }
    }
}

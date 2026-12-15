import QtQuick
import QtQuick.Layouts
import qs.Common

Item {
    id: root

    property bool expanded: false
    property real spacing: Appearance.list.gap
    property bool transitionsEnabled: true
    default property alias content: inner.data
    readonly property var segmentItems: inner.children
    readonly property bool segmentsVisible: expanded || progress > 0
    property real progress: expanded ? 1 : 0
    property bool initialized: false

    Layout.fillWidth: true
    implicitHeight: Math.max(0, inner.implicitHeight * progress)
    visible: segmentsVisible
    enabled: expanded
    clip: progress < 1
    opacity: progress
    Component.onCompleted: initialized = true
    Behavior on progress {
        enabled: root.initialized && root.transitionsEnabled && !!root.parent?.visible
        NumberAnimation {
            duration: Appearance.animation.elementResize.duration
            easing.type: Appearance.animation.elementResize.type
            easing.bezierCurve: Appearance.animation.elementResize.bezierCurve
        }
    }

    ColumnLayout {
        id: inner
        width: root.width
        y: (root.progress - 1) * Math.min(Metrics.spacingL, implicitHeight)
        spacing: root.spacing
    }
}

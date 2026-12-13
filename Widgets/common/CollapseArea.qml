import QtQuick
import QtQuick.Layouts
import qs.Common

Item {
    id: root

    property bool expanded: false
    property real contentOffset: root.expanded ? 0 : -inner.implicitHeight
    default property alias content: inner.data
    readonly property var segmentItems: inner.children
    readonly property bool segmentsVisible: root.expanded

    function refreshOwner() {
        let p = root.parent;
        while (p) {
            if (typeof p.refreshSegments === "function") {
                p.refreshSegments();
                return;
            }
            p = p.parent;
        }
    }

    Layout.fillWidth: true
    clip: true
    implicitHeight: root.expanded ? inner.implicitHeight : 0

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Appearance.animation.expressiveDefaultSpatial.duration
            easing.type: Appearance.animation.expressiveDefaultSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveDefaultSpatial.bezierCurve
        }
    }

    Behavior on contentOffset {
        NumberAnimation {
            duration: Appearance.animation.expressiveDefaultSpatial.duration
            easing.type: Appearance.animation.expressiveDefaultSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveDefaultSpatial.bezierCurve
        }
    }

    onExpandedChanged: {
        root.refreshOwner();
        Qt.callLater(root.refreshOwner);
    }

    ColumnLayout {
        id: inner

        width: root.width
        y: root.contentOffset
        spacing: Appearance.rounding.seam
    }
}

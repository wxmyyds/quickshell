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
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on contentOffset {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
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
        spacing: Metrics.cornerXS
    }
}

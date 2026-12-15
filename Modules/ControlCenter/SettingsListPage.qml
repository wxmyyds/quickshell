pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

PageTransitionLayer {
    id: root
    active: true
    default property alias groups: body.data
    property Item master: null
    property Item banner: null
    readonly property bool contentEnabled: !master || master.checked
    readonly property Item searchLeaf: contentEnabled ? scroll : master
    property alias contentY: scroll.contentY
    property alias contentHeight: scroll.contentHeight
    property alias scrollView: scroll
    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Item {
            id: masterSlot
            Layout.fillWidth: true
            visible: !!root.master
            implicitHeight: root.master?.implicitHeight ?? 0
        }
        Item {
            id: bannerSlot
            Layout.fillWidth: true
            implicitHeight: root.banner?.visible ? root.banner.implicitHeight + Metrics.spacingM : 0
        }
        StyledFlickable {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            enabled: root.contentEnabled
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: body.implicitHeight + body.y
            ColumnLayout {
                id: body
                width: parent.width
                y: root.master ? Metrics.spacingL : 0
                spacing: Metrics.spacingL
                opacity: root.contentEnabled ? 1 : 0
                visible: opacity > 0
                transform: Translate {
                    y: (1 - body.opacity) * -Metrics.spacingM
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Appearance.animation.expressiveEffects.duration
                        easing.type: Appearance.animation.expressiveEffects.type
                        easing.bezierCurve: Appearance.animation.expressiveEffects.bezierCurve
                    }
                }
            }
        }
    }
    onMasterChanged: if (master) {
                         master.parent = masterSlot;
                         master.anchors.fill = masterSlot;
                     }
    onBannerChanged: if (banner) {
                         banner.parent = bannerSlot;
                         banner.width = Qt.binding(() => bannerSlot.width);
                     }
}

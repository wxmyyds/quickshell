import QtQuick
import qs.Common

Item {
    id: root

    property bool active: false
    property bool hubPage: false
    property bool transitionsEnabled: true
    property int direction: hubPage ? -1 : 1
    property bool initialized: false
    default property alias content: contentHost.data
    readonly property bool moving: initialized && transitionsEnabled && !!parent?.visible

    Component.onCompleted: initialized = true
    enabled: active
    visible: active || opacity > 0
    opacity: active ? 1 : 0
    z: active ? 1 : 0

    // Keep anchored and layout-managed geometry stable. Reversals resume at
    // the current opacity and offset, without resetting or scaling glyphs.
    Item {
        id: contentHost
        anchors.fill: parent
        transform: Translate {
            x: root.active ? 0 : (root.LayoutMirroring.enabled ? -1 : 1) * root.direction * Metrics.spacingL
            Behavior on x {
                enabled: root.moving
                NumberAnimation {
                    duration: Appearance.animation.elementResize.duration
                    easing.type: Appearance.animation.elementResize.type
                    easing.bezierCurve: Appearance.animation.elementResize.bezierCurve
                }
            }
        }
    }
    Behavior on opacity {
        enabled: root.moving
        NumberAnimation {
            duration: Appearance.animation.expressiveDefaultEffects.duration
            easing.type: Appearance.animation.expressiveDefaultEffects.type
            easing.bezierCurve: Appearance.animation.expressiveDefaultEffects.bezierCurve
        }
    }
}

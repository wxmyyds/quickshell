import QtQuick
import qs.Common

Item {
    id: root

    required property color backgroundColor
    property bool open: false
    property bool onLeft: true
    // Only the inward edge is free (the surface spans the screen edge), so only
    // the inward top/bottom corners are rounded.
    property int cornerRadius: 24
    default property alias content: contentFrame.data
    // The host combines both viewports into one compositor blur region.
    readonly property alias blurBackgroundItem: revealViewport
    property real revealProgress: 0

    signal closed

    function reset() {
        revealAnimation.stop();
        revealProgress = 0;
    }

    function animateReveal() {
        revealAnimation.stop();
        const targetProgress = open ? 1 : 0;
        if (revealProgress === targetProgress) {
            if (!open) {
                Qt.callLater(() => {
                    if (!root.open && root.visible && root.revealProgress === 0)
                        root.closed();
                });
            }
            return;
        }
        revealAnimation.from = revealProgress;
        revealAnimation.to = targetProgress;
        revealAnimation.duration = Math.round((open ? Animations.durations.sidebarEnter :
                                                      Animations.durations.sidebarExit) * Math.abs(
                                                  targetProgress - revealProgress));
        // Select before start(): an onOpenChanged handler can run before a
        // separate easing binding has observed the new direction.
        revealAnimation.easing.bezierCurve = open ? Animations.curves.emphasizedDecel :
                                                    Animations.curves.emphasizedAccel;
        revealAnimation.start();
    }

    function containsVisiblePoint(localX, localY) {
        return visible && revealViewport.width > 0 && localX >= revealViewport.x && localX < revealViewport.x
                + revealViewport.width && localY >= 0 && localY < height;
    }

    onOpenChanged: animateReveal()
    Component.onCompleted: {
        if (open)
            animateReveal();
    }

    NumberAnimation {
        id: revealAnimation

        target: root
        property: "revealProgress"
        easing.type: Easing.BezierSpline
        onFinished: {
            if (!root.open)
                root.closed();
        }
    }

    Item {
        id: revealViewport

        x: root.onLeft ? 0 : root.width - width
        width: root.width * Math.max(0, Math.min(1, root.revealProgress))
        height: root.height
        clip: true
        // Shape metadata for the compositor blur region, so the blur follows the
        // rounded inward corners instead of covering the corner notches.
        readonly property int topLeftRadius: root.onLeft ? 0 : root.cornerRadius
        readonly property int topRightRadius: root.onLeft ? root.cornerRadius : 0
        readonly property int bottomLeftRadius: root.onLeft ? 0 : root.cornerRadius
        readonly property int bottomRightRadius: root.onLeft ? root.cornerRadius : 0

        Item {
            id: contentFrame

            // Cancel the right-hand viewport's moving origin. Content keeps its
            // final screen position and full layout size throughout the reveal.
            x: -revealViewport.x
            width: root.width
            height: root.height

            Rectangle {
                z: -1
                anchors.fill: parent
                color: root.backgroundColor
                // The surface spans the full screen edge, so only the inward
                // edge is free; round just its top and bottom corners.
                topLeftRadius: root.onLeft ? 0 : root.cornerRadius
                topRightRadius: root.onLeft ? root.cornerRadius : 0
                bottomLeftRadius: root.onLeft ? 0 : root.cornerRadius
                bottomRightRadius: root.onLeft ? root.cornerRadius : 0
            }
        }
    }
}

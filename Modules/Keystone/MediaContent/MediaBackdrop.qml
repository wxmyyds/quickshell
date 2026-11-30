import QtQuick
import Qt5Compat.GraphicalEffects

Item {
    id: root

    required property string artUrl
    // Decode for the expanded panel, independently of its animated geometry.
    required property size sourceSize
    required property real topLeftRadius
    required property real topRightRadius
    required property real bottomLeftRadius
    required property real bottomRightRadius

    Image {
        id: coverArt
        anchors.left: parent.left
        height: parent.height
        width: Math.min(root.width, root.height * 1.5)
        source: root.artUrl
        asynchronous: true
        retainWhileLoading: true
        sourceSize: root.sourceSize
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    // Single mask that combines the panel's corner geometry with the horizontal
    // fade. The corners use the same quadratic-curve path as KeystoneSurface's
    // SurfaceShape so the artwork silhouette matches the island outline; a
    // Rectangle radius would cut a deeper circular arc and expose the island's
    // squarer corner underneath.
    Canvas {
        id: mask

        // The corner geometry belongs to the whole panel, not to the cover art's
        // narrower width. Cover art is left-aligned and fades out before its own
        // right edge, so only the panel's true right edge may carry a rounded
        // corner; placing it at coverArt.width would expose a curved seam where
        // the fade still has some alpha.
        anchors.fill: parent
        visible: false
        layer.enabled: true
        onPaint: {
            const context = getContext("2d");
            context.reset();
            context.clearRect(0, 0, width, height);
            const maxRadius = Math.min(width / 2, height / 2);
            const tl = Math.min(root.topLeftRadius, maxRadius);
            const tr = Math.min(root.topRightRadius, maxRadius);
            const br = Math.min(root.bottomRightRadius, maxRadius);
            const bl = Math.min(root.bottomLeftRadius, maxRadius);
            context.beginPath();
            context.moveTo(tl, 0);
            context.lineTo(width - tr, 0);
            context.quadraticCurveTo(width, 0, width, tr);
            context.lineTo(width, height - br);
            context.quadraticCurveTo(width, height, width - br, height);
            context.lineTo(bl, height);
            context.quadraticCurveTo(0, height, 0, height - bl);
            context.lineTo(0, tl);
            context.quadraticCurveTo(0, 0, tl, 0);
            context.closePath();
            const gradient = context.createLinearGradient(0, 0, coverArt.width, 0);
            gradient.addColorStop(0, "rgba(255, 255, 255, 1)");
            gradient.addColorStop(0.45, "rgba(255, 255, 255, 1)");
            gradient.addColorStop(0.72, "rgba(255, 255, 255, 0.35)");
            gradient.addColorStop(1, "rgba(255, 255, 255, 0)");
            context.fillStyle = gradient;
            context.fill();
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: root
            function onTopLeftRadiusChanged() {
                mask.requestPaint();
            }
            function onTopRightRadiusChanged() {
                mask.requestPaint();
            }
            function onBottomLeftRadiusChanged() {
                mask.requestPaint();
            }
            function onBottomRightRadiusChanged() {
                mask.requestPaint();
            }
        }
    }

    OpacityMask {
        anchors.fill: coverArt
        source: coverArt
        maskSource: mask
    }
}

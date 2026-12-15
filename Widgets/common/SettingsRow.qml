import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property string supportingText: ""
    property bool expandSupportingText: false
    property bool interactive: false
    property bool highlighted: false
    property real iconFill: 1
    property color iconColor: highlighted && !accented ? Appearance.colors.colOnPrimaryContainer :
                                                         Appearance.colors.colOnSurfaceVariant
    property bool iconContainer: true
    property bool accented: false
    property int segmentedIndex: -1
    property int segmentedCount: -1
    property int segmentIndex: -1
    property int segmentCount: -1
    readonly property bool modelSegmented: root.segmentCount > 0 && root.segmentIndex >= 0
    property Component leading
    property alias trailing: trailingSlot.data

    signal clicked

    // Whole-row activation (KernelSU-style): a row that trails a select control
    // opens that menu anchored at the click point; a row that trails a switch
    // toggles it. Internal controls keep their own interaction, so pressing the
    // switch or the value text never double-fires.
    readonly property Item trailingSelect: {
        for (let i = 0; i < trailingSlot.children.length; i += 1) {
            const child = trailingSlot.children[i];
            if (child && child.visible && typeof child.toggleMenuAt === "function")
                return child;
        }
        return null;
    }
    readonly property Item trailingSwitch: {
        for (let i = 0; i < trailingSlot.children.length; i += 1) {
            const child = trailingSlot.children[i];
            if (child && child.visible && child.isStyledSwitch === true)
                return child;
        }
        return null;
    }
    readonly property bool rowActionable: root.interactive || root.trailingSelect !== null
                                          || root.trailingSwitch !== null

    readonly property bool materialSegmentedItem: true
    readonly property real groupRadius: Appearance.rounding.group
    readonly property real innerRadius: Appearance.rounding.seam
    readonly property bool isGroupFirst: root.modelSegmented ? root.segmentIndex === 0 : root.segmentedIndex
                                                               <= 0
    readonly property bool isGroupLast: root.modelSegmented ? root.segmentIndex === root.segmentCount - 1 : (
                                                                  root.segmentedCount <= 0
                                                                  ? root.segmentedIndex <= 0 :
                                                                    root.segmentedIndex
                                                                    === root.segmentedCount - 1)
    readonly property real restingTop: isGroupFirst ? groupRadius : innerRadius
    readonly property real restingBottom: isGroupLast ? groupRadius : innerRadius
    readonly property bool pressed: pointer.pressed && root.rowActionable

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

    onSegmentIndexChanged: if (root.modelSegmented)
                               root.refreshOwner()

    onVisibleChanged: root.refreshOwner()
    Component.onCompleted: root.refreshOwner()

    implicitHeight: Math.max(root.supportingText.length > 0 ? Appearance.list.twoLineHeight : Appearance.list.oneLineHeight,
                             rowLayout.implicitHeight + Appearance.list.topPadding
                             + Appearance.list.bottomPadding)
    topLeftRadius: pressed ? groupRadius : restingTop
    topRightRadius: topLeftRadius
    bottomLeftRadius: pressed ? groupRadius : restingBottom
    bottomRightRadius: bottomLeftRadius
    color: {
        if (root.accented || root.highlighted) {
            if (pointer.pressed && root.rowActionable)
                return Appearance.colors.colPrimaryContainerActive;

            if (pointer.containsMouse && root.rowActionable)
                return Appearance.colors.colPrimaryContainerHover;

            return Appearance.colors.colPrimaryContainer;
        }

        if (pointer.pressed && root.rowActionable)
            return Appearance.colors.colLayer3Active;

        if (pointer.containsMouse && root.rowActionable)
            return Appearance.colors.colLayer3Hover;

        return Appearance.colors.colLayer3;
    }
    opacity: enabled ? 1 : 0.38
    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }
    }

    Behavior on topLeftRadius {
        NumberAnimation {
            duration: Appearance.animation.expressiveDefaultSpatial.duration
            easing.type: Appearance.animation.expressiveDefaultSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveDefaultSpatial.bezierCurve
        }
    }

    Behavior on bottomLeftRadius {
        NumberAnimation {
            duration: Appearance.animation.expressiveDefaultSpatial.duration
            easing.type: Appearance.animation.expressiveDefaultSpatial.type
            easing.bezierCurve: Appearance.animation.expressiveDefaultSpatial.bezierCurve
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }
    }

    RowLayout {
        id: rowLayout

        z: 1
        spacing: Appearance.list.betweenSpace

        anchors {
            fill: parent
            leftMargin: Appearance.list.leadingSpace
            rightMargin: Appearance.list.trailingSpace
            topMargin: Appearance.list.topPadding
            bottomMargin: Appearance.list.bottomPadding
        }

        // Leading slot only takes part when the row actually has an icon or a
        // leading delegate. An icon-less row's title therefore starts at the
        // icon edge (16dp), not at the text column of icon rows, and the 12dp
        // between-space collapses with it.
        Item {
            id: leadingSlot

            readonly property bool hasLeading: root.leading !== null || root.iconName.length > 0

            visible: hasLeading
            Layout.preferredWidth: Appearance.list.leadingSlot
            Layout.preferredHeight: Appearance.list.leadingSlot
            Layout.alignment: Qt.AlignVCenter

            Loader {
                anchors.fill: parent
                active: root.leading !== null
                sourceComponent: root.leading
            }

            // MD3E list items use a bare Material icon; the row itself carries
            // the surface, so no circular container is drawn here.
            MaterialSymbol {
                visible: root.leading === null && root.iconName.length > 0
                anchors.centerIn: parent
                text: root.iconName
                iconSize: Appearance.list.leadingIconSize
                fill: root.iconFill
                color: root.iconColor
                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.animation.expressiveFastEffects.duration
                        easing.type: Appearance.animation.expressiveFastEffects.type
                        easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Metrics.dividerWidth

            Text {
                Layout.fillWidth: true
                text: root.title
                color: root.highlighted || root.accented ? Appearance.colors.colOnPrimaryContainer :
                                                           Appearance.colors.colOnSurface
                font.family: Fonts.ui
                font.pixelSize: root.supportingText.length > 0 ? Typography.bodyMedium.pixelSize :
                                                                 Typography.bodyLarge.pixelSize
                font.weight: root.supportingText.length > 0 ? Typography.bodyMedium.weight : Font.Medium
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: root.supportingText.length > 0
                text: root.supportingText
                textFormat: Text.PlainText
                color: root.highlighted || root.accented ? Appearance.colors.colOnPrimaryContainer :
                                                           Appearance.colors.colOnSurfaceVariant
                font.family: Fonts.ui
                font.pixelSize: 12
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                Binding on maximumLineCount {
                    when: !root.expandSupportingText
                    value: 2
                }
            }
        }

        RowLayout {
            id: trailingSlot

            Layout.alignment: Qt.AlignVCenter
            spacing: Appearance.list.betweenSpace
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        enabled: root.enabled && root.rowActionable
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (root.interactive) {
                root.clicked();
            } else if (root.trailingSelect !== null && root.trailingSelect.enabled) {
                root.trailingSelect.forceActiveFocus();
                root.trailingSelect.toggleMenuAt(root.trailingSelect.mapFromItem(root, mouse.x, mouse.y));
            } else if (root.trailingSwitch !== null) {
                root.trailingSwitch.activate();
            }
        }
    }
}

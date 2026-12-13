import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

Rectangle {
    id: root

    property string iconName: ""
    property string title: ""
    property string supportingText: ""
    property bool interactive: false
    property bool highlighted: false
    property real iconFill: 1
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
    readonly property bool pressed: pointer.pressed && root.interactive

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

    implicitHeight: Math.max(Metrics.controlHeightXL, rowLayout.implicitHeight + Metrics.spacingS * 2)
    topLeftRadius: pressed ? groupRadius : restingTop
    topRightRadius: topLeftRadius
    bottomLeftRadius: pressed ? groupRadius : restingBottom
    bottomRightRadius: bottomLeftRadius
    color: {
        if (root.accented || root.highlighted) {
            if (pointer.pressed && root.interactive)
                return Appearance.colors.colPrimaryContainerActive;

            if (pointer.containsMouse && root.interactive)
                return Appearance.colors.colPrimaryContainerHover;

            return Appearance.colors.colPrimaryContainer;
        }

        if (pointer.pressed && root.interactive)
            return Appearance.colors.colLayer3Active;

        if (pointer.containsMouse && root.interactive)
            return Appearance.colors.colLayer3Hover;

        return Appearance.colors.colLayer3;
    }
    opacity: enabled ? 1 : 0.45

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
        spacing: Metrics.spacingS

        anchors {
            fill: parent
            leftMargin: Metrics.spacingS
            rightMargin: Metrics.spacingS
            topMargin: Metrics.spacingS
            bottomMargin: Metrics.spacingS
        }

        Loader {
            visible: root.leading !== null
            active: visible
            Layout.preferredWidth: visible ? Metrics.controlHeightM : 0
            Layout.preferredHeight: visible ? Metrics.controlHeightM : 0
            sourceComponent: root.leading
        }

        Item {
            id: iconSlot

            visible: root.leading === null && root.iconName.length > 0
            Layout.preferredWidth: visible ? Metrics.controlHeightM : 0
            Layout.preferredHeight: Metrics.controlHeightM

            Rectangle {
                anchors.fill: parent
                visible: root.iconContainer
                radius: Appearance.rounding.full
                color: root.highlighted && !root.accented ? Appearance.colors.colPrimaryContainer :
                                                            Appearance.colors.colLayer2
            }

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.iconName
                iconSize: root.iconContainer ? Metrics.iconM - Metrics.spacingXXS : Metrics.iconM
                fill: root.iconFill
                color: root.highlighted && !root.accented ? Appearance.colors.colOnPrimaryContainer :
                                                            Appearance.colors.colOnLayer2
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
                color: root.highlighted || root.accented ? Appearance.colors.colOnPrimaryContainer :
                                                           Appearance.colors.colOnLayer1
                font.family: Fonts.ui
                font.pixelSize: 12
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
            }
        }

        RowLayout {
            id: trailingSlot

            Layout.alignment: Qt.AlignVCenter
            spacing: Metrics.spacingXS
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        enabled: root.enabled && root.interactive
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}

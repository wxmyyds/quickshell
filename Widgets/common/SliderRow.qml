import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

Rectangle {
    id: root

    property string iconName: ""
    property string iconSource: ""
    property string displayedIconName: root.iconName
    property string title: ""
    property string supportingText: ""
    property real iconFill: 1
    property bool iconContainer: false
    default property alias content: bodyContent.data
    property alias trailing: trailingSlot.data

    property int segmentedIndex: -1
    property int segmentedCount: -1
    property int segmentIndex: -1
    property int segmentCount: -1
    readonly property bool modelSegmented: root.segmentCount > 0 && root.segmentIndex >= 0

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

    implicitHeight: contentColumn.implicitHeight + Metrics.spacingS * 2
    Layout.fillWidth: true
    topLeftRadius: restingTop
    topRightRadius: restingTop
    bottomLeftRadius: restingBottom
    bottomRightRadius: restingBottom
    color: Appearance.colors.colLayer3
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

    ColumnLayout {
        id: contentColumn

        anchors {
            fill: parent
            leftMargin: Metrics.spacingS
            rightMargin: Metrics.spacingS
            topMargin: Metrics.spacingS
            bottomMargin: Metrics.spacingS
        }
        spacing: Metrics.spacingXS

        RowLayout {
            Layout.fillWidth: true
            visible: root.iconName.length > 0 || root.iconSource.length > 0 || root.title.length > 0
                     || trailingSlot.children.length > 0
            spacing: Metrics.spacingS

            Item {
                visible: root.iconName.length > 0 || root.iconSource.length > 0
                Layout.preferredWidth: visible ? Metrics.controlHeightM : 0
                Layout.preferredHeight: Metrics.controlHeightM

                Rectangle {
                    anchors.fill: parent
                    visible: root.iconContainer
                    radius: Appearance.rounding.full
                    color: Appearance.colors.colLayer2
                }

                ThemeIcon {
                    id: sourceIcon

                    anchors.centerIn: parent
                    visible: root.iconSource.length > 0 && status === Image.Ready
                    width: 24
                    height: 24
                    iconSource: root.iconSource
                    sourceSize: Qt.size(24, 24)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: !sourceIcon.visible
                    text: root.displayedIconName
                    iconSize: root.iconContainer ? Metrics.iconM - Metrics.spacingXXS : Metrics.iconM
                    fill: root.iconFill
                    color: Appearance.colors.colOnLayer2
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Metrics.dividerWidth

                Text {
                    Layout.fillWidth: true
                    visible: root.title.length > 0
                    text: root.title
                    color: Appearance.colors.colOnSurface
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
                    color: Appearance.colors.colOnLayer1
                    font.family: Fonts.ui
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                id: trailingSlot

                Layout.alignment: Qt.AlignVCenter
                spacing: Metrics.spacingXS
            }
        }

        ColumnLayout {
            id: bodyContent

            Layout.fillWidth: true
            spacing: Metrics.spacingXS
        }
    }
}

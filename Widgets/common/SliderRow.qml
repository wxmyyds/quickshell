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
    // Deprecated no-op: MD3E list items have no icon container; kept so existing
    // callers that pass iconContainer: false keep binding.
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

    implicitHeight: contentColumn.implicitHeight + Appearance.list.topPadding + Appearance.list.bottomPadding
    Layout.fillWidth: true
    topLeftRadius: restingTop
    topRightRadius: restingTop
    bottomLeftRadius: restingBottom
    bottomRightRadius: restingBottom
    color: Appearance.colors.colLayer3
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

    ColumnLayout {
        id: contentColumn

        anchors {
            fill: parent
            leftMargin: Appearance.list.leadingSpace
            rightMargin: Appearance.list.trailingSpace
            topMargin: Appearance.list.topPadding
            bottomMargin: Appearance.list.bottomPadding
        }
        spacing: Metrics.spacingXS

        RowLayout {
            Layout.fillWidth: true
            visible: root.iconName.length > 0 || root.iconSource.length > 0 || root.title.length > 0
                     || trailingSlot.children.length > 0
            spacing: Appearance.list.betweenSpace

            Item {
                id: leadingIcon

                readonly property bool hasLeading: root.iconName.length > 0 || root.iconSource.length > 0

                visible: hasLeading
                Layout.preferredWidth: Appearance.list.leadingSlot
                Layout.preferredHeight: Appearance.list.leadingSlot

                ThemeIcon {
                    id: sourceIcon

                    anchors.centerIn: parent
                    visible: root.iconSource.length > 0 && status === Image.Ready
                    width: Appearance.list.leadingIconSize
                    height: Appearance.list.leadingIconSize
                    iconSource: root.iconSource
                    sourceSize: Qt.size(Appearance.list.leadingIconSize, Appearance.list.leadingIconSize)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: !sourceIcon.visible
                    text: root.displayedIconName
                    iconSize: Appearance.list.leadingIconSize
                    fill: root.iconFill
                    color: Appearance.colors.colOnSurfaceVariant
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
                spacing: Appearance.list.betweenSpace
            }
        }

        ColumnLayout {
            id: bodyContent

            Layout.fillWidth: true
            spacing: Metrics.spacingXS
        }
    }
}

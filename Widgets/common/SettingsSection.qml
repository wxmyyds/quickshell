import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

Rectangle {
    id: root

    property string title: ""
    property string iconName: ""
    property string supportingText: ""
    property real pullExpansion: 0
    property real contentSpacing: Appearance.rounding.seam
    // General subpages use the same semantic grouping without the overview
    // page's card containment. Keep the default so first-level pages retain
    // their existing visual language.
    property bool flat: false
    // Heading badges retain their tonal container on both flat and card sections.
    property bool flatIconContainer: true
    readonly property bool hasIconContainer: !root.flat || root.flatIconContainer
    property alias headerTrailing: headerTrailingSlot.data
    default property alias content: body.data

    implicitHeight: sectionLayout.implicitHeight
    radius: 0
    color: "transparent"

    ColumnLayout {
        id: sectionLayout

        spacing: Metrics.spacingS + root.pullExpansion * 1.5

        anchors {
            fill: parent
            margins: 0
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.title.length > 0 || root.iconName.length > 0 || headerTrailingSlot.children.length
                     > 0
            spacing: Metrics.spacingS

            Rectangle {
                visible: root.iconName.length > 0
                Layout.preferredWidth: root.hasIconContainer ? Metrics.controlHeightM : Metrics.iconM
                Layout.preferredHeight: root.hasIconContainer ? Metrics.controlHeightM : Metrics.iconM
                radius: root.hasIconContainer ? Appearance.rounding.normal : 0
                color: root.hasIconContainer ? Appearance.colors.colSecondaryContainer : "transparent"

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: root.iconName
                    iconSize: Metrics.iconM
                    fill: 1
                    color: root.hasIconContainer ? Appearance.colors.colOnSecondaryContainer :
                                                   Appearance.colors.colOnSurfaceVariant
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.title.length > 0
                text: root.title
                color: Appearance.colors.colOnSurface
                font.family: Typography.titleMedium.family
                font.pixelSize: Typography.titleMedium.pixelSize
                font.weight: Typography.titleMedium.weight
                elide: Text.ElideRight
            }

            RowLayout {
                id: headerTrailingSlot

                visible: children.length > 0
                Layout.alignment: Qt.AlignVCenter
                spacing: Metrics.spacingS
            }
        }

        Text {
            Layout.fillWidth: true
            visible: root.supportingText.length > 0
            text: root.supportingText
            color: Appearance.colors.colOnSurfaceVariant
            font.family: Fonts.ui
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }

        SegmentedColumn {
            id: body

            Layout.fillWidth: true
            itemSpacing: root.contentSpacing + root.pullExpansion
        }
    }
}

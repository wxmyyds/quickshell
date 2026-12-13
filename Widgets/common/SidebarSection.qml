import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components

ColumnLayout {
    id: root

    property string title: ""
    property string supportingText: ""
    property real contentSpacing: Appearance.rounding.seam
    property alias headerTrailing: headerTrailingSlot.data
    default property alias content: cardBody.data

    Layout.fillWidth: true
    spacing: Metrics.spacingS

    RowLayout {
        Layout.fillWidth: true
        visible: root.title.length > 0 || headerTrailingSlot.children.length > 0
        spacing: Metrics.spacingS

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
        id: cardBody

        Layout.fillWidth: true
        itemSpacing: root.contentSpacing
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

ColumnLayout {
    id: root
    default property alias rows: body.data
    property string title: ""
    Layout.fillWidth: true
    spacing: Metrics.spacingS
    visible: body.implicitHeight > 0
    Text {
        visible: root.title.length > 0
        Layout.leftMargin: Metrics.spacingL
        Layout.fillWidth: true
        text: root.title
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        color: Appearance.colors.colOnSurfaceVariant
        font.family: Fonts.ui
        font.pixelSize: Typography.labelLarge.pixelSize
        font.weight: Font.Medium
    }
    SegmentedColumn {
        id: body
        Layout.fillWidth: true
        itemSpacing: Appearance.list.gap
    }
}

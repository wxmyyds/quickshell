pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Widgets.common

// A standalone editor uses the actual list surface so SegmentedColumn can
// assign corners exactly as it does for neighbouring settings rows.
SettingsInlineField {
    id: root

    property string labelText: ""
    property string supportingText: ""
    property string errorText: ""
    readonly property real messageHeight: message.text.length ? message.implicitHeight + Metrics.spacingXS : 0

    error: errorText.length > 0
    Accessible.name: labelText
    Accessible.description: message.text
    implicitHeight: Math.max(Appearance.list.oneLineHeight, label.implicitHeight + contentHeight + 2 * Metrics.spacingS)
                    + messageHeight
    editorHeight: height - messageHeight
    leftPadding: Appearance.list.leadingSpace
    trailingInset: trailingContent ? Metrics.spacingXS : Appearance.list.trailingSpace
    topPadding: label.implicitHeight + Metrics.spacingS
    bottomPadding: Metrics.spacingS + messageHeight
    horizontalAlignment: TextInput.AlignLeft
    opacity: enabled ? 1 : 0.38
    color: error ? accent : Appearance.colors.colOnSurface

    background: SettingsRow {
        opacity: 1
        color: root.hovered && root.enabled ? Appearance.colors.colLayer3Hover : Appearance.colors.colLayer3
        border.width: root.activeFocus || root.error ? Metrics.spacingXXS : 0
        border.color: root.accent
    }

    Text {
        id: label
        x: root.leftPadding
        y: Metrics.spacingS
        width: Math.max(0, root.width - root.leftPadding - root.rightPadding)
        text: root.labelText
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Typography.labelMedium.family
        font.pixelSize: Typography.labelMedium.pixelSize
        font.weight: Typography.labelMedium.weight
        color: root.activeFocus || root.error ? root.accent : Appearance.colors.colOnSurfaceVariant
        Accessible.ignored: true
    }
    Text {
        id: message
        x: root.leftPadding
        y: root.editorHeight - Metrics.spacingXS
        width: Math.max(0, root.width - root.leftPadding - Appearance.list.trailingSpace)
        text: root.error ? root.errorText : root.supportingText
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        font.family: Typography.bodySmall.family
        font.pixelSize: Typography.bodySmall.pixelSize
        font.weight: Typography.bodySmall.weight
        color: root.error ? Appearance.colors.colError : Appearance.colors.colOnSurfaceVariant
    }
}

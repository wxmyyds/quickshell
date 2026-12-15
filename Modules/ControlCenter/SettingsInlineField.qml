pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Basic
import qs.Common
import qs.Widgets.common

// Keep the editor itself as the focus target, including during shortcut recording.
Basic.TextField {
    id: root

    property bool error: false
    property bool passwordToggle: false
    property bool passwordVisible: false
    property Component trailingContent: passwordToggle ? passwordButton : null
    property real trailingContentWidth: Metrics.touchTarget
    property real trailingInset: 0
    property real editorHeight: height
    readonly property alias fieldItem: root
    readonly property color accent: error ? Appearance.colors.colError : Appearance.colors.colPrimary

    implicitWidth: Metrics.controlHeightM * 3
    implicitHeight: Math.max(Metrics.controlHeightS, contentHeight + Metrics.spacingS, trailingContent
                             ? Metrics.touchTarget : 0)
    padding: 0
    leftPadding: 0
    rightPadding: trailingInset + (trailingContent ? trailingContentWidth + Metrics.spacingXS : 0)
    horizontalAlignment: TextInput.AlignRight
    verticalAlignment: TextInput.AlignVCenter
    activeFocusOnTab: true
    selectByMouse: true
    hoverEnabled: true
    renderType: Text.QtRendering
    echoMode: passwordToggle && !passwordVisible ? TextInput.Password : TextInput.Normal
    color: enabled ? accent : Appearance.applyAlpha(Appearance.colors.colOnSurface, 0.38)
    selectionColor: Appearance.colors.colPrimaryContainer
    selectedTextColor: Appearance.colors.colOnPrimaryContainer
    placeholderTextColor: enabled ? Appearance.colors.colOnSurfaceVariant : Appearance.applyAlpha(
                                        Appearance.colors.colOnSurface, 0.38)
    font.family: Typography.bodyLarge.family
    font.pixelSize: Typography.bodyLarge.pixelSize
    font.weight: Typography.bodyLarge.weight

    background: Item {
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.enabled && (root.activeFocus || root.hovered || root.error || !root.length)
            color: root.error || root.activeFocus ? root.accent : Appearance.colors.colOutlineVariant
            height: root.activeFocus || root.error ? Metrics.spacingXXS : Metrics.dividerWidth
        }
    }

    Loader {
        anchors.right: parent.right
        anchors.rightMargin: root.trailingInset
        y: (root.editorHeight - height) / 2
        width: root.trailingContentWidth
        height: Math.min(root.editorHeight, Metrics.touchTarget)
        sourceComponent: root.trailingContent
        z: 1
    }

    Component {
        id: passwordButton
        IconButton {
            controlSize: Metrics.touchTarget
            iconName: root.passwordVisible ? "visibility_off" : "visibility"
            accessibleName: root.passwordVisible ? qsTranslate("OutlinedTextField", "Hide password") :
                                                   qsTranslate("OutlinedTextField", "Show password")
            onClicked: root.passwordVisible = !root.passwordVisible
        }
    }
}

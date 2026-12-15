import QtQuick
import qs.Common
import qs.Components
import qs.Widgets.common

// Port of the inline ShortcutChip used by Modules/ControlCenter/ShortcutsPage.
// Inline `component` declarations are unreliable here, so the chip lives in its
// own file. Chips show the binding text (e.g. "Mod+D"), an optional remove
// affordance for user-managed bindings, and an error container when the binding
// collides with another action.
RippleButton {
    id: root

    property bool recordingStyle: false
    property bool conflicting: false
    property bool removable: false
    property bool removalEnabled: true
    property string removalLabel: ""

    signal removeRequested

    implicitWidth: label.implicitWidth + leftPadding + rightPadding
    implicitHeight: Metrics.controlHeightS
    height: Metrics.controlHeightS
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    topPadding: 0
    bottomPadding: 0
    leftPadding: Metrics.spacingM
    rightPadding: root.removable ? removeButton.width + Metrics.spacingXS * 2 : Metrics.spacingM
    buttonRadius: Appearance.rounding.small
    buttonRadiusPressed: buttonRadius
    containerColor: root.conflicting ? Appearance.m3colors.m3errorContainer : root.recordingStyle
                                       ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
    stateLayerColor: root.conflicting ? Appearance.m3colors.m3onErrorContainer : root.recordingStyle
                                        ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer0
    rippleColor: root.stateLayerColor
    stateLayerOpacity: Appearance.interaction.hoverStateLayerOpacity
    focusStateLayerOpacity: Appearance.interaction.focusStateLayerOpacity
    pressedStateLayerOpacity: Appearance.interaction.pressedStateLayerOpacity

    IconButton {
        id: removeButton

        z: 2
        anchors.right: parent.right
        anchors.rightMargin: Metrics.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        controlSize: Metrics.controlHeightS - Metrics.spacingXS * 2
        iconSize: Metrics.iconS
        iconName: "close"
        iconColor: root.stateLayerColor
        visible: root.removable
        enabled: root.removalEnabled
        accessibleName: root.removalLabel !== "" ? root.removalLabel : qsTranslate("ShortcutsPage", "Delete")
        showTooltip: false
        onClicked: root.removeRequested()
    }

    contentItem: Text {
        id: label

        text: root.text
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        color: root.stateLayerColor
        font.family: Typography.labelMedium.family
        font.pixelSize: Typography.labelMedium.pixelSize
    }
}

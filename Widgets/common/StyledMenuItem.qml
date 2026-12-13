import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Components

MenuItem {
    id: root

    property string iconName: ""
    property bool destructive: false
    readonly property color foreground: !enabled ? Appearance.applyAlpha(Appearance.colors.colOnSurface, 0.38) :
                                                   destructive ? Appearance.m3colors.m3error : root.checked
                                                                 ? Appearance.menu.selectedContentColor :
                                                                   Appearance.colors.colOnSurface

    // MD3E selectable row (androidx SelectableDropdownMenuItem): min height
    // 44dp, 12dp content padding, inset 4dp from the group edge. Unselected
    // rows carry the extraSmall (4dp) corner; selected rows morph to the
    // 12dp selected shape with a tertiaryContainer fill.
    implicitHeight: visible ? Appearance.menu.itemMinHeight : 0
    leftPadding: Appearance.menu.itemHorizontalPadding
    rightPadding: Appearance.menu.itemHorizontalPadding
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    indicator: null
    arrow: null

    // The 4dp inset from the group edge is provided by the Menu's horizontal
    // padding (itemOuterMargin); the row surface fills the item rect.
    background: Item {
        Rectangle {
            anchors.fill: parent
            radius: root.checked ? Appearance.menu.selectedItemRadius : Appearance.menu.itemRadius
            color: root.checked ? Appearance.menu.selectedContainerColor : "transparent"

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: root.foreground
                opacity: root.down ? Appearance.interaction.pressedStateLayerOpacity : root.highlighted
                                     || root.activeFocus ? Appearance.interaction.focusStateLayerOpacity :
                                                           root.hovered
                                                           ? Appearance.interaction.hoverStateLayerOpacity : 0
            }
        }
    }

    contentItem: RowLayout {
        spacing: Appearance.menu.iconTextSpacing
        MaterialSymbol {
            // Selected rows show the leading check (androidx
            // AnimatedVisibility on selectedLeadingIcon).
            Layout.alignment: Qt.AlignVCenter
            visible: root.checked
            text: "check"
            iconSize: Appearance.menu.iconSize
            color: root.foreground
        }
        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            visible: root.iconName !== "" && !root.checked
            text: root.iconName
            iconSize: Appearance.menu.iconSize
            color: root.foreground
        }
        // Reserve the leading slot for a checkable row that has no icon so the
        // label keeps a single x across selected and unselected states.
        Item {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Appearance.menu.iconSize
            Layout.preferredHeight: Appearance.menu.iconSize
            visible: root.checkable && !root.checked && root.iconName === ""
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            textFormat: Text.PlainText
            font.family: Fonts.ui
            font.pixelSize: Typography.labelLarge.pixelSize
            font.weight: Typography.labelLarge.weight
            color: root.foreground
            elide: Text.ElideRight
        }
    }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Components

MenuItem {
    id: root

    property string iconName: ""
    property bool destructive: false
    property bool firstInGroup: root.menu?.rowGeometry?.first === root
    property bool lastInGroup: root.menu?.rowGeometry?.last === root
    readonly property color foreground: !enabled ? Appearance.applyAlpha(Appearance.colors.colOnSurface, 0.38) :
                                                   destructive ? Appearance.m3colors.m3error : root.checked
                                                                 ? Appearance.menu.selectedContentColor :
                                                                   Appearance.colors.colOnSurface

    implicitWidth: Math.ceil(implicitContentWidth + leftPadding + rightPadding)
    // Popup visibility is inherited. Measure available actions even before opening.
    property bool included: true
    visible: included
    implicitHeight: included ? Appearance.menu.itemMinHeight : 0
    leftPadding: Appearance.menu.itemHorizontalPadding
    rightPadding: Appearance.menu.itemHorizontalPadding
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    indicator: null
    arrow: null

    // The 4dp inset from the group edge is provided by the Menu's horizontal
    // padding (itemOuterMargin); the row surface fills the item rect.
    background: MenuRowSurface {
        first: root.firstInGroup
        last: root.lastInGroup
        selected: root.checked
        pressed: root.down
        highlighted: root.enabled && (root.hovered || root.highlighted || root.visualFocus)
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

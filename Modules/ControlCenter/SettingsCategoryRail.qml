pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common
import "SettingsNavigation.js" as Navigation

ListView {
    id: root
    required property string category
    signal selected(string route)
    clip: true
    spacing: Metrics.spacingXS
    model: Navigation.categories
    currentIndex: Navigation.categories.indexOf(root.category)
    boundsBehavior: Flickable.StopAtBounds
    onCurrentIndexChanged: Qt.callLater(root.reveal)
    function reveal() {
        if (currentIndex >= 0)
            positionViewAtIndex(currentIndex, ListView.Contain);
    }
    delegate: RippleButton {
        id: tab
        required property string modelData
        readonly property var route: SpotlightCatalog.route(modelData)
        readonly property var placeholder: {
            const language = Qt.uiLanguage;
            return Navigation.placeholder(modelData);
        }
        readonly property bool active: modelData === root.category
        width: root.width
        height: Metrics.controlHeightL
        enabled: !!route
        opacity: enabled ? 1 : 0.38
        buttonRadius: Appearance.rounding.full
        containerColor: active ? Appearance.colors.colSecondaryContainer : "transparent"
        stateLayerColor: active ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnSurface
        hoverStateLayerOpacity: Appearance.interaction.hoverStateLayerOpacity
        focusStateLayerOpacity: Appearance.interaction.focusStateLayerOpacity
        pressedStateLayerOpacity: Appearance.interaction.pressedStateLayerOpacity
        focusPolicy: Qt.StrongFocus
        Accessible.name: label.text
        Accessible.selected: active
        onClicked: root.selected(modelData)
        contentItem: RowLayout {
            spacing: Metrics.spacingM
            MaterialSymbol {
                Layout.leftMargin: Metrics.spacingL
                text: tab.route ? tab.route.icon : tab.placeholder?.icon || ""
                iconSize: Metrics.iconM
                fill: tab.active ? 1 : 0
                color: tab.active ? Appearance.colors.colOnSecondaryContainer :
                                    Appearance.colors.colOnSurfaceVariant
            }
            Text {
                id: label
                Layout.fillWidth: true
                Layout.rightMargin: Metrics.spacingM
                text: tab.route ? SpotlightCatalog.title(tab.modelData) : tab.placeholder?.title || ""
                textFormat: Text.PlainText
                color: tab.active ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnSurface
                font.family: Fonts.ui
                font.pixelSize: Typography.bodyMedium.pixelSize
                font.weight: tab.active ? Font.Medium : Font.Normal
                elide: Text.ElideRight
            }
        }
    }
}

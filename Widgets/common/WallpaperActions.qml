import QtQuick
import qs.Common

Item {
    id: root
    property bool actionsEnabled: true
    property real topRadius: Appearance.rounding.normal
    property real bottomRadius: topRadius
    property string fileTooltip: qsTranslate("WallpaperPage", "Choose folder")
    property string clearTooltip: qsTranslate("WallpaperPage", "Clear wallpaper")
    signal chooseFile
    signal chooseColor
    signal clearWallpaper
    component HoverActionButton: IconButton {
        id: action

        property bool darkOverlay: false

        controlSize: 32
        iconSize: 18
        iconFill: 1
        iconColor: action.darkOverlay ? "white" : Appearance.colors.colOnSurface
        normalContainerColor: action.darkOverlay ? Appearance.applyAlpha("white", 0.18) :
                                                   Appearance.colors.colSurfaceContainerHigh
        hoverStateLayerColor: action.darkOverlay ? Appearance.applyAlpha("white", 0.28) :
                                                   Appearance.colors.colSurfaceContainerHighest
        pressedStateLayerColor: action.darkOverlay ? Appearance.applyAlpha("white", 0.36) :
                                                     Appearance.colors.colLayer3Active
    }

    HoverHandler {
        id: overlayHover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
        color: Appearance.applyAlpha(Appearance.m3colors.m3scrim, 0.7)
        opacity: overlayHover.hovered || activeFocus ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.animation.expressiveFastEffects.duration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: 4

            HoverActionButton {
                iconName: "folder_open"
                tooltipText: root.fileTooltip
                darkOverlay: true
                enabled: root.actionsEnabled
                onClicked: root.chooseFile()
            }

            HoverActionButton {
                iconName: "palette"
                tooltipText: qsTranslate("WallpaperPage", "Choose color")
                darkOverlay: true
                enabled: root.actionsEnabled
                onClicked: root.chooseColor()
            }

            HoverActionButton {
                iconName: "clear"
                tooltipText: root.clearTooltip
                darkOverlay: true
                enabled: root.actionsEnabled
                onClicked: root.clearWallpaper()
            }
        }
    }
}

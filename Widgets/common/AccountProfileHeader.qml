pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Common
import qs.Modules.Wallpaper

Rectangle {
    id: root

    required property string wallpaperPath
    required property string previewWallpaperPath
    signal bannerFileActivated
    signal bannerColorActivated
    signal bannerCleared

    implicitHeight: Math.max(128, Math.min(220, width * 0.28))
    radius: Appearance.rounding.group
    color: Appearance.colors.colPrimaryContainer

    // Keep the saved texture alive while the palette editor previews a draft.
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: coverMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        WallpaperImageViewport {
            anchors.fill: parent
            sourcePath: root.wallpaperPath
        }
        Loader {
            anchors.fill: parent
            active: root.previewWallpaperPath !== ""
            sourceComponent: WallpaperImageViewport {
                sourcePath: root.previewWallpaperPath
            }
        }
    }
    Rectangle {
        id: coverMask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
    WallpaperActions {
        anchors.fill: parent
        topRadius: root.radius
        fileTooltip: qsTr("Choose banner image")
        clearTooltip: qsTr("Reset to desktop wallpaper")
        onChooseFile: root.bannerFileActivated()
        onChooseColor: root.bannerColorActivated()
        onClearWallpaper: root.bannerCleared()
    }
}

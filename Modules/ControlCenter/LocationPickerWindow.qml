import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts
import Quickshell
import QtQuick.Effects
import qs.Common
import qs.Modules.Map
import qs.Widgets.common

FloatingWindow {
    id: root

    property var parentModal: null
    property bool locationLoading: false
    signal automaticLocationRequested
    property real centerLatitude: 0
    property real centerLongitude: 0
    property real markerLatitude: 0
    property real markerLongitude: 0
    property real zoomLevel: 12
    property real bearing: 0
    property real tilt: 0

    signal cameraChanged(real latitude, real longitude, real zoom, real bearing, real tilt)
    signal markerChanged(real latitude, real longitude)
    signal restoreRequested
    signal saveRequested
    signal dismissed

    function recenter(latitudeValue, longitudeValue, zoomValue, bearingValue, tiltValue) {
        map.recenter(latitudeValue, longitudeValue, zoomValue, bearingValue, tiltValue);
    }

    function showWindow() {
        root.visible = true;
    }

    function dismiss() {
        root.visible = false;
        root.dismissed();
    }

    visible: false
    parentWindow: root.parentModal
    // Stable compositor rule identity; visible headings remain localized.
    title: "clavis-control-center-location-picker"
    implicitWidth: 920
    implicitHeight: 680
    minimumSize: Qt.size(600, 440)
    color: "transparent"
    Material.theme: Appearance.m3colors.darkmode ? Material.Dark : Material.Light
    Material.accent: Appearance.colors.colPrimary
    onClosed: root.dismiss()

    FilledCardSurface {
        id: mapFrame

        anchors.fill: parent
        clip: true
        layer.enabled: true
        layer.samples: 4

        MapLibreView {
            id: map

            anchors.fill: parent
            active: root.visible
            styleUrl: "https://tiles.openfreemap.org/styles/liberty"
            copyrightsVisible: false
            centerLatitude: root.centerLatitude
            centerLongitude: root.centerLongitude
            markerLatitude: root.markerLatitude
            markerLongitude: root.markerLongitude
            markerVisible: true
            markerDraggable: true
            zoomLevel: root.zoomLevel
            bearing: root.bearing
            tilt: root.tilt
            onCameraMoved: (latitudeValue, longitudeValue, zoom, bearingValue, tiltValue) => {
                root.cameraChanged(latitudeValue, longitudeValue, zoom, bearingValue, tiltValue);
            }
            onMarkerMoved: (latitudeValue, longitudeValue) => {
                root.markerChanged(latitudeValue, longitudeValue);
            }
        }

        LocationPickerToolbar {
            expanded: true
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Metrics.spacingL
            onCenterRequested: map.recenter(root.markerLatitude, root.markerLongitude, root.zoomLevel)
            onRestoreRequested: root.restoreRequested()
            onResizeRequested: root.dismiss()
        }
        Rectangle {
            id: mapActions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Metrics.spacingM
            implicitHeight: footer.implicitHeight + Metrics.spacingM * 2
            radius: Appearance.rounding.large
            color: Appearance.colors.colSurfaceContainerHigh
            RowLayout {
                id: footer
                anchors.fill: parent
                anchors.margins: Metrics.spacingM
                spacing: Metrics.spacingS
                Text {
                    Layout.fillWidth: true
                    text: Number(root.markerLatitude).toFixed(6) + ", " + Number(root.markerLongitude).toFixed(
                              6)
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Appearance.colors.colOnSurface
                    font.family: Fonts.numeric
                    font.pixelSize: Typography.bodyMedium.pixelSize
                }
                InlineBusyIndicator {
                    busy: root.locationLoading
                }
                ActionButton {
                    text: qsTranslate("LocationPicker", "Use automatic location")
                    iconName: "my_location"
                    enabled: !root.locationLoading
                    onClicked: root.automaticLocationRequested()
                }
                ActionButton {
                    text: qsTr("Save location")
                    iconName: "save"
                    filled: true
                    enabled: !root.locationLoading
                    onClicked: root.saveRequested()
                }
            }
        }
        LocationMapAttribution {
            anchors.left: parent.left
            anchors.bottom: mapActions.top
            anchors.leftMargin: Metrics.spacingL
            anchors.bottomMargin: Metrics.spacingS
            width: Math.min(implicitWidth, parent.width - 2 * Metrics.spacingL)
        }

        FocusScope {
            anchors.fill: parent
            focus: root.visible
            Keys.onEscapePressed: event => {
                root.dismiss();
                event.accepted = true;
            }
        }

        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mapFrameMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Rectangle {
            id: mapFrameMask

            width: mapFrame.width
            height: mapFrame.height
            radius: mapFrame.radius
            visible: false
            layer.enabled: true
        }
    }
}

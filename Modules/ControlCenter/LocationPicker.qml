import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.Common
import qs.Modules.Map
import qs.Services
import qs.Widgets.common

ColumnLayout {
    id: root

    property var parentModal: null
    property bool settingsField: false
    readonly property var coordinateField: coordinateLoader.item
    property bool active: visible
    property real candidateLatitude: Number(WeatherPlugin.latitude)
    property real candidateLongitude: Number(WeatherPlugin.longitude)
    property real cameraLatitude: candidateLatitude
    property real cameraLongitude: candidateLongitude
    readonly property real initialZoom: 12
    readonly property real initialBearing: 0
    readonly property real initialTilt: 0
    property real mapZoom: initialZoom
    property real mapBearing: initialBearing
    property real mapTilt: initialTilt
    property string coordinateError: ""
    readonly property bool expanded: expandedWindow.visible

    function coordinateText(latitudeValue, longitudeValue) {
        return Number(latitudeValue).toFixed(6) + ", " + Number(longitudeValue).toFixed(6);
    }

    function setCandidate(latitudeValue, longitudeValue) {
        root.candidateLatitude = latitudeValue;
        root.candidateLongitude = longitudeValue;
        root.coordinateField.text = root.coordinateText(latitudeValue, longitudeValue);
        root.coordinateError = "";
    }

    function commitCoordinate() {
        const values = root.coordinateField.text.trim().split(/[\s,]+/);
        if (values.length !== 2 || values[0] === "" || values[1] === "") {
            root.coordinateError = qsTr("Enter latitude and longitude");
            return;
        }
        const latitudeValue = Number(values[0]);
        const longitudeValue = Number(values[1]);
        if (!isFinite(latitudeValue) || latitudeValue < -90 || latitudeValue > 90) {
            root.coordinateError = qsTr("Latitude must be between -90 and 90");
            return;
        }
        if (!isFinite(longitudeValue) || longitudeValue < -180 || longitudeValue > 180) {
            root.coordinateError = qsTr("Longitude must be between -180 and 180");
            return;
        }
        root.setCandidate(latitudeValue, longitudeValue);
        root.cameraLatitude = latitudeValue;
        root.cameraLongitude = longitudeValue;
        embeddedMap.recenter(latitudeValue, longitudeValue, root.mapZoom);
        expandedWindow.recenter(latitudeValue, longitudeValue, root.mapZoom);
    }

    function returnToSavedLocation() {
        const latitudeValue = Number(WeatherPlugin.latitude);
        const longitudeValue = Number(WeatherPlugin.longitude);
        root.setCandidate(latitudeValue, longitudeValue);
        root.cameraLatitude = latitudeValue;
        root.cameraLongitude = longitudeValue;
        root.mapZoom = root.initialZoom;
        root.mapBearing = root.initialBearing;
        root.mapTilt = root.initialTilt;
        embeddedMap.recenter(latitudeValue, longitudeValue, root.initialZoom, root.initialBearing,
                             root.initialTilt);
        expandedWindow.recenter(latitudeValue, longitudeValue, root.initialZoom, root.initialBearing,
                                root.initialTilt);
    }

    function saveCoordinate() {
        root.commitCoordinate();
        if (root.coordinateError !== "")
            return;

        WeatherPlugin.setManualLocation(root.candidateLatitude, root.candidateLongitude, root.coordinateText(
                                            root.candidateLatitude, root.candidateLongitude));
    }

    function useAutomaticLocation() {
        WeatherPlugin.clearManualLocation();
    }

    function openWindow() {
        if (!expanded)
            returnToSavedLocation();
        expandedWindow.showWindow();
    }

    function closeChildWindows() {
        expandedWindow.dismiss();
    }

    onActiveChanged: if (!active && expanded)
                         closeChildWindows()
    spacing: settingsField ? Appearance.list.gap : Metrics.spacingM

    Item {
        Layout.fillWidth: true
        implicitHeight: 280 + 2 * mapFrame.anchors.margins
        SettingsRow {
            anchors.fill: parent
            visible: root.settingsField
        }
        Rectangle {
            id: mapFrame
            anchors.fill: parent
            anchors.margins: root.settingsField ? Metrics.spacingS : 0
            radius: root.settingsField ? Appearance.rounding.small : Appearance.rounding.large
            color: Appearance.colors.colSurfaceContainerHigh
            clip: true
            layer.enabled: true
            layer.samples: 4

            MapLibreView {
                id: embeddedMap

                anchors.fill: parent
                active: root.active && !root.expanded
                styleUrl: "https://tiles.openfreemap.org/styles/liberty"
                copyrightsVisible: false
                centerLatitude: root.cameraLatitude
                centerLongitude: root.cameraLongitude
                markerLatitude: root.candidateLatitude
                markerLongitude: root.candidateLongitude
                markerVisible: true
                markerDraggable: true
                zoomLevel: root.mapZoom
                bearing: root.mapBearing
                tilt: root.mapTilt
                onCameraMoved: (latitudeValue, longitudeValue, zoom, bearingValue, tiltValue) => {
                    root.mapZoom = zoom;
                    root.cameraLatitude = latitudeValue;
                    root.cameraLongitude = longitudeValue;
                    root.mapBearing = bearingValue;
                    root.mapTilt = tiltValue;
                }
                onMarkerMoved: (latitudeValue, longitudeValue) => {
                    return root.setCandidate(latitudeValue, longitudeValue);
                }
            }

            LocationPickerToolbar {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Metrics.spacingM
                onCenterRequested: embeddedMap.recenter(root.candidateLatitude, root.candidateLongitude,
                                                        root.mapZoom)
                onRestoreRequested: root.returnToSavedLocation()
                onResizeRequested: expandedWindow.showWindow()
            }
            LocationMapAttribution {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: Metrics.spacingM
                width: Math.min(implicitWidth, parent.width - 2 * Metrics.spacingM)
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
    Loader {
        id: coordinateLoader
        Layout.fillWidth: true
        sourceComponent: root.settingsField ? settingsEditor : defaultEditor
        Component {
            id: settingsEditor
            SettingsFormField {
                labelText: qsTr("Coordinates")
                errorText: root.coordinateError
                text: root.coordinateText(root.candidateLatitude, root.candidateLongitude)
                onTextChanged: root.coordinateError = ""
                onAccepted: root.commitCoordinate()
                onEditingFinished: root.commitCoordinate()
            }
        }
        Component {
            id: defaultEditor
            OutlinedTextField {
                labelText: qsTr("Coordinates")
                errorText: root.coordinateError
                text: root.coordinateText(root.candidateLatitude, root.candidateLongitude)
                onTextChanged: root.coordinateError = ""
                onAccepted: root.commitCoordinate()
                onEditingFinished: root.commitCoordinate()
            }
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !WeatherPlugin.loading && WeatherPlugin.errorMessage !== ""
        message: WeatherPlugin.errorMessage
        tone: "error"
    }
    Item {
        id: actions
        Layout.fillWidth: true
        Layout.topMargin: root.settingsField ? Metrics.spacingM - Appearance.list.gap : 0
        implicitHeight: Metrics.controlHeightM
        readonly property real sideSpace: (width - automatic.implicitWidth) / 2 - Metrics.spacingS
        ActionButton {
            id: restore
            anchors.left: parent.left
            visible: implicitWidth - Metrics.spacingL <= actions.sideSpace
            width: Math.min(implicitWidth, actions.sideSpace)
            text: qsTr("Return to saved location")
            onClicked: root.returnToSavedLocation()
        }
        IconButton {
            anchors.left: parent.left
            visible: !restore.visible
            iconName: "restore"
            accessibleName: restore.text
            onClicked: root.returnToSavedLocation()
        }
        ActionButton {
            id: automatic
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("Use automatic location")
            iconName: "my_location"
            enabled: !WeatherPlugin.loading
            onClicked: root.useAutomaticLocation()
            InlineBusyIndicator {
                anchors.centerIn: parent
                busy: WeatherPlugin.loading
            }
            contentColor: WeatherPlugin.loading ? "transparent" : Appearance.colors.colPrimary
        }
        ActionButton {
            id: save
            anchors.right: parent.right
            visible: implicitWidth - Metrics.spacingL <= actions.sideSpace
            width: Math.min(implicitWidth, actions.sideSpace)
            text: qsTr("Save location")
            filled: true
            enabled: !WeatherPlugin.loading && root.coordinateError === ""
            onClicked: root.saveCoordinate()
        }
        IconButton {
            anchors.right: parent.right
            visible: !save.visible
            variant: "filled"
            iconName: "save"
            enabled: save.enabled
            accessibleName: save.text
            onClicked: root.saveCoordinate()
        }
    }
    Connections {
        function onDataChanged() {
            if (WeatherPlugin.hasManualLocation || WeatherPlugin.locationName === "")
                return;

            root.candidateLatitude = Number(WeatherPlugin.latitude);
            root.candidateLongitude = Number(WeatherPlugin.longitude);
            root.cameraLatitude = root.candidateLatitude;
            root.cameraLongitude = root.candidateLongitude;
            root.setCandidate(root.candidateLatitude, root.candidateLongitude);
            embeddedMap.recenter(root.candidateLatitude, root.candidateLongitude, root.mapZoom);
            expandedWindow.recenter(root.candidateLatitude, root.candidateLongitude, root.mapZoom);
        }

        target: WeatherPlugin
    }

    LocationPickerWindow {
        id: expandedWindow

        parentModal: root.parentModal
        locationLoading: WeatherPlugin.loading
        onAutomaticLocationRequested: root.useAutomaticLocation()
        centerLatitude: root.cameraLatitude
        centerLongitude: root.cameraLongitude
        markerLatitude: root.candidateLatitude
        markerLongitude: root.candidateLongitude
        zoomLevel: root.mapZoom
        bearing: root.mapBearing
        tilt: root.mapTilt
        onCameraChanged: (latitudeValue, longitudeValue, zoom, bearingValue, tiltValue) => {
            root.mapZoom = zoom;
            root.mapBearing = bearingValue;
            root.mapTilt = tiltValue;
            root.cameraLatitude = latitudeValue;
            root.cameraLongitude = longitudeValue;
        }
        onMarkerChanged: (latitudeValue, longitudeValue) => {
            return root.setCandidate(latitudeValue, longitudeValue);
        }
        onSaveRequested: root.saveCoordinate()
        onRestoreRequested: root.returnToSavedLocation()
    }
}

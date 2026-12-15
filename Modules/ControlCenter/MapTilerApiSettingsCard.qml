import QtQuick
import Clavis.WeatherMap

WeatherServiceApiKeyCard {
    id: root

    invalidKeyText: qsTr("Enter a valid MapTiler API key")
    configured: WeatherMapPlugin.mapTilerConfigured
    credentialsReady: WeatherMapPlugin.credentialsReady
    busy: WeatherMapPlugin.credentialBusy
    checking: !WeatherMapPlugin.credentialsReady || WeatherMapPlugin.mapTilerStatus === "loading_credentials"
    statusError: WeatherMapPlugin.mapTilerStatus === "keychain_error"
    storeAction: value => {
        return WeatherMapPlugin.storeMapTilerApiKey(value);
    }

    Connections {
        function onCredentialOperationFinished(operation, success, message) {
            if (operation === "maptiler_store")
                root.completeOperation(success, message);
        }

        target: WeatherMapPlugin
    }
}

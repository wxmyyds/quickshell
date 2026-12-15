import QtQuick
import Clavis.WeatherMap

WeatherServiceApiKeyCard {
    id: root

    invalidKeyText: qsTr("Enter a valid OpenWeather API key")
    configured: WeatherMapPlugin.apiConfigured
    credentialsReady: WeatherMapPlugin.credentialsReady
    busy: WeatherMapPlugin.credentialBusy
    checking: !WeatherMapPlugin.credentialsReady || WeatherMapPlugin.status === "loading_credentials"
    statusError: WeatherMapPlugin.status === "keychain_error"
    storeAction: value => {
        return WeatherMapPlugin.storeApiKey(value);
    }

    Connections {
        function onCredentialOperationFinished(operation, success, message) {
            if (operation === "openweather_store")
                root.completeOperation(success, message);
        }

        target: WeatherMapPlugin
    }
}

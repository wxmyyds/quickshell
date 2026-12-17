pragma Singleton
import QtQuick
import Quickshell
import Clavis.Runtime

Singleton {
    id: root
    readonly property string route: ControlCenterService.controlCenterWindow?.routeId || ""
    readonly property bool presented: ControlCenterService.visible && (route === "network-internet.hotspot"
                                                                       || route
                                                                       === "network-internet.hotspot.settings")
    property string ssid: "Clavis"
    property string password: ""
    property string upstream: "auto"
    property string security: "wpa-psk"
    property string band: ""
    property bool hidden: false
    property bool startAfterSave: false
    readonly property WifiHotspot backend: WifiHotspot {
        monitoring: root.presented
    }
    readonly property bool supported: typeof backend.startConfigured === "function"
    onPresentedChanged: if (!presented) {
                            password = "";
                            startAfterSave = false;
                        }
    function start() {
        if (!supported || backend.busy || backend.active)
            return;
        backend.startConfigured(ssid, password, {
                                    security,
                                    band,
                                    hidden,
                                    upstream
                                });
        if (backend.busy)
            password = "";
    }
}

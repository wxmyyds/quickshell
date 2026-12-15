pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    property double now: Date.now()

    function refreshNow() {
        root.now = Date.now();
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refreshNow()
    }
}

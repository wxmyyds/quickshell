pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property bool busy: terminal.running
    property string error: ""

    function open() {
        if (busy)
            return;
        error = "";
        terminal.running = true;
    }

    // Only passwd talks to the controlling terminal. Keep its final PAM message
    // visible even when the terminal emulator closes on command completion.
    Process {
        id: terminal
        command: ["/usr/bin/env", "/usr/bin/xdg-terminal-exec", "--", "/usr/bin/bash", "-c",
            '/usr/bin/passwd; read -r -p "$1"', "clavis-password", qsTr("Press Enter to close.")]
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                root.error = qsTr(
                            "Could not complete the terminal session. Check your default terminal and xdg-terminal-exec.");
        }
    }
}

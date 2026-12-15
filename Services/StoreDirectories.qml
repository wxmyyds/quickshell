pragma Singleton

import Quickshell
import Quickshell.Io
import qs.Common

Singleton {
    id: root

    // null = pending, zero = ready. Keep configuration and state independent:
    // failure of one XDG location must not block the other.
    property var configStatus: null
    property var stateStatus: null

    Process {
        command: ["mkdir", "-p", "--", Paths.configHome]
        running: true
        onExited: code => root.configStatus = code
    }
    Process {
        command: ["mkdir", "-p", "--", Paths.stateHome]
        running: true
        onExited: code => root.stateStatus = code
    }
}

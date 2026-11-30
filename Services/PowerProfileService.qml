pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    // power-profiles-daemon exposes power-saver/balanced/performance through
    // the UPower QML service. This is the only source for the power-mode
    // toggles: the sidebar reflects this state and never drives CPU governors
    // or other backends directly. PowerProfile.toString() is used because the
    // profile enum is not a reliable integer binding here.
    readonly property bool available: PowerProfiles !== null
    readonly property string profileName: root.available ? PowerProfile.toString(PowerProfiles.profile) : ""
    readonly property bool performanceAvailable: root.available && PowerProfiles.hasPerformanceProfile

    readonly property bool balancedActive: root.profileName === "Balanced"
    readonly property bool performanceActive: root.profileName === "Performance"
    readonly property bool powerSaverActive: root.profileName === "PowerSaver"

    function setProfile(profile) {
        if (!root.available || PowerProfiles.profile === profile)
            return;
        PowerProfiles.profile = profile;
    }

    // The two sidebar toggles are mutually exclusive: enabling one selects that
    // profile and clears the other; disabling an active toggle returns to the
    // balanced baseline.
    function togglePerformance() {
        if (root.performanceActive)
            root.setProfile(PowerProfile.Balanced);
        else
            root.setProfile(PowerProfile.Performance);
    }

    function togglePowerSaver() {
        if (root.powerSaverActive)
            root.setProfile(PowerProfile.Balanced);
        else
            root.setProfile(PowerProfile.PowerSaver);
    }
}

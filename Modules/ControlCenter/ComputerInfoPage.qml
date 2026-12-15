pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Layouts
import Quickshell
import Clavis.Niri
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services
import "../../Common/functions/DisplayConfiguration.js" as Display
import "../../Common/functions/SystemFormat.js" as Format

SettingsListPage {
    id: root

    property bool presentationActive: false
    property var outputs: Niri.outputSnapshot()
    readonly property string consumer: "computer-info:" + root.toString()
    readonly property string terminal: {
        const state = DefaultApplicationsService.stateFor("terminal");
        return DefaultApplicationsService.applicationForId(state.currentId)?.name || "";
    }

    function updateConsumers(active) {
        SystemIdentityService.setUptimeConsumer(consumer, active);
        SystemMonitorService.setConsumerModules(consumer, active ? ["gpu", "memory", "disk"] : []);
        if (active)
            SystemIdentityService.requestShellVersion();
    }

    function known(value) {
        const text = String(value || "").trim();
        return text.toLowerCase() === "unknown" ? "" : text;
    }

    function displayText(output) {
        const label = known(output.model) || output.name;
        const mode = output.modes.find(m => Display.modeString(m) === output.currentMode);
        if (!mode)
            return label;
        const resolution = qsTr("%1 × %2 · %3 Hz").arg(mode.width).arg(mode.height).arg(mode.refreshMilliHz
                                                                                        / 1000);
        return [label, resolution].filter(Boolean).join(" · ");
    }

    onPresentationActiveChanged: updateConsumers(presentationActive)
    Component.onDestruction: if (presentationActive)
                                 updateConsumers(false)

    Connections {
        target: Niri
        function onOutputsChanged() {
            root.outputs = Niri.outputSnapshot();
        }
    }

    banner: InlineStatusBanner {
        visible: message.length > 0
        message: SystemIdentityService.errorMessage || SystemMonitorService.errorMessage
        tone: "error"
    }

    Item {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Metrics.spacingS
        implicitWidth: Metrics.iconL * 3
        implicitHeight: implicitWidth

        ThemeIcon {
            id: logo
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(width, height)
            iconSource: {
                const revision = themeRevision;
                const distro = SystemIdentityService.distroId.toLowerCase();
                const name = distro === "arch" ? "archlinux" : distro;
                if (!/^[a-z0-9._-]+$/.test(name))
                    return "";
                for (const candidate of ["distributor-logo-" + name, "start-here-" + name, name + "-logo"]) {
                    if (Quickshell.hasThemeIcon(candidate))
                        return Quickshell.iconPath(candidate, true);
                }
                for (const suffix of ["-logo.svg", "-logo.png"]) {
                    const path = StandardPaths.locate(StandardPaths.GenericDataLocation, "pixmaps/" + name
                                                      + suffix);
                    if (path.toString())
                        return path;
                }
                return Quickshell.iconPath("distributor-logo", true);
            }
        }
        MaterialSymbol {
            anchors.centerIn: parent
            visible: logo.status !== Image.Ready
            text: "computer"
            iconSize: parent.height
            color: Appearance.colors.colPrimary
        }
    }

    SettingsListGroup {
        title: qsTr("Device")
        SettingsValue {
            title: qsTr("Distribution")
            value: SystemIdentityService.ready ? SystemIdentityService.distroName : "—"
        }
        SettingsValue {
            title: qsTr("Model")
            value: root.known(SystemIdentityService.productName) || "—"
        }
        SettingsValue {
            title: qsTr("Linux kernel")
            value: root.known(SystemIdentityService.kernelRelease) || "—"
        }
        SettingsValue {
            title: qsTr("Shell")
            value: [root.known(SystemIdentityService.shellName), SystemIdentityService.shellVersion].filter(
                Boolean).join(" ") || "—"
        }
        SettingsValue {
            title: qsTr("Display")
            value: root.outputs.filter(output => output.enabled).map(root.displayText).join("\n") || "—"
        }
        SettingsValue {
            title: qsTr("Compositor")
            value: root.known(SystemIdentityService.wmName) || "—"
        }
        SettingsValue {
            title: qsTr("Default terminal")
            value: root.terminal || "—"
        }
        SettingsValue {
            title: qsTr("CPU")
            value: root.known(SystemIdentityService.cpuModelName) || "—"
        }
        SettingsValue {
            title: qsTr("GPU")
            value: SystemMonitorService.gpus.map(gpu => root.known(gpu.name) || root.known(gpu.vendor)).filter(
                       Boolean).join("\n") || "—"
        }
        SettingsValue {
            title: qsTr("Memory")
            value: Format.bytes(SystemMonitorService.memory.totalBytes)
        }
        SettingsValue {
            title: qsTr("Storage")
            value: SystemMonitorService.disks.map(disk => disk.deviceTotalBytes || disk.totalBytes).filter(
                       bytes => bytes > 0).map(Format.bytes).join(" · ") || "—"
        }
        SettingsValue {
            title: qsTr("Computer")
            value: SystemIdentityService.ready ? SystemIdentityService.chassis : "—"
        }
        SettingsValue {
            title: qsTr("Host name")
            value: SystemIdentityService.ready ? SystemIdentityService.hostName : "—"
        }
        SettingsValue {
            title: qsTr("Architecture")
            value: root.known(SystemIdentityService.architecture) || "—"
        }
        SettingsValue {
            title: qsTr("Uptime")
            value: SystemIdentityService.ready ? SystemIdentityService.uptimeText : "—"
        }
    }
    SettingsListGroup {
        title: qsTr("Software")
        SettingsValue {
            title: qsTr("Clavis version")
            value: SystemIdentityService.clavisVersion || "—"
        }
        SettingsLink {
            enabled: false
            title: qsTr("Check for updates")
            supportingText: qsTr("Currently unavailable")
        }
    }
}

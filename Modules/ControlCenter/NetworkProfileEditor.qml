import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    property var target: null
    readonly property bool isWired: target?.type === "wired"
    property bool profileRemoved: false
    readonly property var profile: {
        if (!target || profileRemoved)
            return null;

        if (target.nativeSettings) {
            const profiles = isWired ? NetworkService.wiredProfiles : NetworkService.savedWifiProfiles;
            return profiles.find(item => {
                return item.uuid === target.uuid;
            }) || null;
        }
        const currentNetwork = !isWired ? NetworkService.allWifiNetworks.find(item => {
            return item.deviceName === target.deviceName && item.ssid === target.ssid;
        }) : null;
        const currentProfiles = currentNetwork ? currentNetwork.profiles : target.profiles;
        if (currentProfiles && currentProfiles.length > 0)
            return currentProfiles[0];

        if (isWired) {
            const interfaceName = String(target.deviceName || target.name || "");
            for (const wiredProfile of NetworkService.wiredProfiles) {
                if (wiredProfile.deviceName === interfaceName)
                    return wiredProfile;
            }
        }
        return null;
    }
    readonly property var nativeNetwork: target && target.nativeNetwork ? target.nativeNetwork : profile
                                                                          ? profile.nativeNetwork : null
    readonly property bool connectionIsActive: {
        if (!nativeNetwork?.connected)
            return false;
        const details = NetworkService.runtimeDetails;
        return !profile || details.interfaceName !== profile.deviceName || !details.connectionUuid
                || details.connectionUuid === profile.uuid;
    }
    readonly property var wiredDevice: isWired && profile ? NetworkService.wiredDevices.find(device => {
        return device.deviceName === profile.deviceName;
    }) || null : null
    property var original: null
    property string loadedProfileUuid: ""
    property string mode: "auto"
    property string address: ""
    property string gateway: ""
    property string dns: ""

    property bool customDns: false
    readonly property string effectiveDns: root.customDns ? root.normalizeDns(root.dns) : ""
    readonly property bool manual: mode === "manual"
    readonly property bool modeSupported: manual || mode === "auto" || mode === "auto-dns"
    readonly property string method: !manual && customDns && modeSupported ? "auto-dns" : mode === "auto-dns"
                                                                             ? "auto" : mode
    property bool addressTouched: false
    property bool gatewayTouched: false
    property bool dnsTouched: false
    property bool saving: false
    property string errorMessage: ""
    property string successMessage: ""

    readonly property bool dirty: !!original && (method !== original.method || (manual && (address.trim()
                                                                                           !== original.address
                                                                                           || gateway.trim()
                                                                                           !== original.gateway))
                                                 || (method !== "auto" && effectiveDns !== normalizeDns(
                                                         original.dns)))
    readonly property bool addressValid: !manual || validCidr(address)
    readonly property bool gatewayValid: !manual || gateway.trim() === "" || validIpv4(gateway.trim())
    readonly property bool dnsValid: !customDns || (manual && !effectiveDns) || (!!effectiveDns
                                                                                 && effectiveDns.split(
                                                                                     ",").every(value
                                                                                                => root.validIpv4(
                                                                                                       value)))
    readonly property bool formValid: modeSupported && addressValid && gatewayValid && dnsValid
    signal connectRequested(var profile)
    signal profileForgotten

    function validIpv4(value) {
        const parts = String(value || "").split(".");
        if (parts.length !== 4)
            return false;

        return parts.every(part => {
            return /^\d{1,3}$/.test(part) && Number(part) >= 0 && Number(part) <= 255;
        });
    }

    function validCidr(value) {
        const pieces = String(value || "").trim().split("/");
        return pieces.length === 2 && validIpv4(pieces[0]) && /^\d{1,2}$/.test(pieces[1]) && Number(pieces[1])
                >= 0 && Number(pieces[1]) <= 32;
    }

    function normalizeDns(value) {
        return String(value || "").trim().split(/[\s,]+/).filter(item => {
            return item.length > 0;
        }).join(",");
    }

    function loadProfile() {
        root.addressTouched = false;
        root.gatewayTouched = false;
        root.dnsTouched = false;
        const snapshot = NetworkService.profileSnapshot(root.profile);
        if (!snapshot) {
            root.original = null;
            root.loadedProfileUuid = "";
            return;
        }
        root.loadedProfileUuid = String(root.profile.uuid || "");
        root.original = snapshot;
        root.mode = snapshot.method;
        root.customDns = snapshot.method === "auto-dns" || (snapshot.method === "manual"
                                                            && snapshot.dns.length > 0);
        root.address = snapshot.address;
        root.gateway = snapshot.gateway;
        root.dns = snapshot.dns;
    }

    function resetEditor() {
        root.profileRemoved = false;
        root.saving = false;
        root.errorMessage = "";
        root.successMessage = "";
        root.loadProfile();
    }

    function apply() {
        if (!root.formValid || !root.profile || !root.dirty || NetworkService.busy || root.saving)
            return;
        root.errorMessage = "";
        root.successMessage = "";
        // writeProfile can also complete synchronously for normalized values.
        root.saving = true;
        NetworkService.writeProfile(root.profile, {
                                        method: root.method,
                                        address: root.address.trim(),
                                        gateway: root.gateway.trim(),
                                        dns: root.effectiveDns,
                                        autoconnect: NetworkService.profileSnapshot(root.profile)
                                                     ?.autoconnect ?? root.original.autoconnect
                                    });
    }

    onDirtyChanged: if (dirty)
                        root.successMessage = ""
    Component.onCompleted: root.resetEditor()
    onTargetChanged: root.resetEditor()
    onProfileChanged: {
        const uuid = String(root.profile ? root.profile.uuid || "" : "");
        if (uuid === root.loadedProfileUuid)
            return;

        if (root.target && root.target.nativeSettings && uuid.length === 0 && root.loadedProfileUuid.length
                > 0) {
            root.profileRemoved = true;
            root.original = null;
            root.loadedProfileUuid = "";
            root.profileForgotten();
            return;
        }
        const discardedChanges = root.dirty;
        root.loadProfile();
        if (discardedChanges)
            root.errorMessage = qsTr("The active network profile changed; unapplied changes were discarded");
    }

    Connections {
        function onProfileWriteSucceeded(uuid) {
            if (!root.profile || uuid !== root.profile.uuid)
                return;

            root.saving = false;
            root.errorMessage = "";
            root.loadProfile();
            root.successMessage = root.connectionIsActive ? qsTr(
                                                                "Profile saved; reconnect to fully apply the new IPv4 settings") :
                                                            qsTr("Profile saved");
        }

        function onProfileWriteFailed(uuid, message) {
            if (!root.profile || uuid !== root.profile.uuid)
                return;

            root.saving = false;
            root.successMessage = "";
            root.errorMessage = message;
        }

        function onProfileForgetSucceeded(uuid) {
            if (!root.target || uuid !== String(root.target.uuid || ""))
                return;

            root.profileRemoved = true;
            root.profileForgotten();
        }

        function onProfileForgetFailed(uuid, message) {
            if (!root.target || uuid !== String(root.target.uuid || ""))
                return;

            root.errorMessage = message;
        }

        target: NetworkService
    }

    banner: InlineStatusBanner {
        visible: message.length > 0
        tone: root.successMessage && !root.errorMessage ? "info" : "error"
        message: root.errorMessage || root.successMessage || NetworkService.lastError
    }
    SettingsListGroup {
        title: qsTr("Basic information")
        SettingsValue {
            title: qsTr("Profile name")
            value: root.profile?.name || qsTr("No editable profile")
        }
        SettingsValue {
            visible: !root.isWired
            title: qsTr("SSID")
            value: root.profile?.ssid || "—"
        }
        SettingsValue {
            title: qsTr("Interface")
            value: root.profile?.deviceName || root.target?.deviceName || "—"
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        spacing: Metrics.spacingS
        enabled: !NetworkService.busy && !root.saving
        InlineBusyIndicator {
            busy: NetworkService.wifiConnecting && NetworkService.connectTargetSsid === root.target?.ssid
        }
        ActionButton {
            visible: root.profile !== null && !root.isWired
            text: qsTr("Forget")
            iconName: "delete"
            onClicked: {
                root.errorMessage = "";
                root.successMessage = "";
                NetworkService.forgetProfile(root.profile);
            }
        }
        ActionButton {
            visible: !!root.nativeNetwork
            text: root.connectionIsActive ? qsTr("Disconnect") : qsTr("Connect")
            iconName: root.connectionIsActive ? "link_off" : "link"
            enabled: root.connectionIsActive || !root.isWired || !!root.wiredDevice?.hasLink
            onClicked: {
                root.errorMessage = "";
                root.successMessage = "";
                if (root.connectionIsActive)
                    NetworkService.disconnectNetwork(root.target);
                else
                    root.connectRequested(root.profile || root.target);
            }
        }
    }
    SettingsListGroup {
        visible: !!root.profile
        enabled: !root.saving
        title: qsTr("IPv4")
        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("IP settings")
            supportingText: root.modeSupported ? qsTr(
                                                     "DHCP obtains an address automatically; static uses the fields below") :
                                                 root.mode
            trailing: StyledButtonGroup {
                model: [
                    {
                        value: "auto",
                        label: qsTr("DHCP")
                    },
                    {
                        value: "manual",
                        label: qsTr("Static")
                    }
                ]
                currentValue: root.mode === "auto-dns" ? "auto" : root.mode
                onValueSelected: value => root.mode = value
            }
        }
        CollapseArea {
            expanded: root.manual
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("IP address / prefix")
                supportingText: root.addressTouched && !root.addressValid ? qsTr(
                                                                                "Enter a valid IPv4 CIDR, such as 192.168.1.50/24") :
                                                                            qsTr("For example 192.168.1.50/24")
                trailing: SettingsInlineField {
                    Layout.preferredWidth: Math.min(200, root.width * 0.48)
                    Accessible.name: qsTr("IPv4 address / CIDR")
                    text: root.address
                    error: root.addressTouched && !root.addressValid
                    onTextEdited: {
                        root.address = text;
                        root.addressTouched = true;
                    }
                    onEditingFinished: root.addressTouched = true
                }
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Gateway")
                supportingText: root.gatewayTouched && !root.gatewayValid ? qsTr(
                                                                                "Enter a valid IPv4 gateway") :
                                                                            ""
                trailing: SettingsInlineField {
                    Layout.preferredWidth: Math.min(200, root.width * 0.48)
                    Accessible.name: qsTr("Gateway")
                    text: root.gateway
                    error: root.gatewayTouched && !root.gatewayValid
                    onTextEdited: {
                        root.gateway = text;
                        root.gatewayTouched = true;
                    }
                }
            }
        }
    }
    SettingsListGroup {
        title: qsTr("IPv6")
        visible: !!root.profile
        SettingsValue {
            title: qsTr("IP settings")
            value: qsTr("Currently unavailable")
            enabled: false
        }
    }
    SettingsListGroup {
        visible: !!root.profile
        enabled: !root.saving && root.modeSupported
        title: qsTr("DNS")
        SettingsToggle {
            title: qsTr("Custom DNS servers")
            checked: root.customDns
            onToggled: value => root.customDns = value
        }
        CollapseArea {
            expanded: root.customDns
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("IPv4 DNS")
                supportingText: !root.dnsValid ? qsTr("Enter at least one valid IPv4 DNS address") : qsTr(
                                                     "Separate addresses with commas")
                trailing: SettingsInlineField {
                    Layout.preferredWidth: Math.min(240, root.width * 0.48)
                    Accessible.name: qsTr("IPv4 DNS")
                    text: root.dns
                    error: root.dnsTouched && !root.dnsValid
                    onTextEdited: {
                        root.dns = text;
                        root.dnsTouched = true;
                    }
                }
            }
            SettingsValue {
                title: qsTr("IPv6 DNS")
                value: qsTr("Currently unavailable")
                enabled: false
            }
        }
    }
    SettingsListGroup {
        title: qsTr("MAC address")
        visible: !!root.profile
        SettingsValue {
            title: qsTr("Randomized MAC address")
            value: qsTr("Currently unavailable")
            enabled: false
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        visible: !!root.profile
        InlineBusyIndicator {
            busy: root.saving
        }
        ActionButton {
            text: qsTr("Apply")
            iconName: "save"
            filled: true
            enabled: root.dirty && root.formValid && !root.saving && !NetworkService.busy
            onClicked: root.apply()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common
import "WifiAddress.js" as Address

SettingsListGroup {
    id: root
    title: qsTr("Advanced settings")
    property var original: ({})
    property string method: "auto"
    property string privacy: ""
    readonly property bool manual: method === "manual"
    readonly property bool valid: !manual || ((!!v4.text.trim() || !!v6.text.trim()) && !v4.invalid && !v6.invalid
                                              && !dns4.invalid && !dns6.invalid && !gw4.invalid &&
                                              !gw6.invalid)
    readonly property var changes: buildChanges()
    readonly property bool dirty: changes.length > 0

    function load(fields) {
        original = fields || {};
        method = original["ipv4.method"] === "manual" || original["ipv6.method"] === "manual" ? "manual" :
                                                                                                "auto";


        privacy = original["802-11-wireless.cloned-mac-address"] || "";
        for (const field of [v4, v6, gw4, gw6, dns4, dns6])
            field.text = original[field.key] || "";
    }

    function buildChanges() {
        const result = [];
        for (const [family, address, gateway, dns] of [["ipv4", v4, gw4, dns4], ["ipv6", v6, gw6, dns6]]) {
            const previous = original[family + ".method"] || "auto";
            const addresses = Address.entries(address.text).join(",");
            if (manual && addresses) {
                if (previous !== "manual")
                    result.push(family + ".method", "manual");
                if (addresses !== Address.entries(original[address.key] || "").join(","))
                    result.push(address.key, addresses);
                if (gateway.text.trim() !== (original[gateway.key] || ""))
                    result.push(gateway.key, gateway.text.trim());
            } else if (previous === "manual") {
                result.push(family + ".method", "auto", address.key, "", gateway.key, "");
            }
            if (manual) {
                const servers = Address.entries(dns.text).join(",");
                if (servers !== Address.entries(original[dns.key] || "").join(","))
                    result.push(dns.key, servers, family + ".ignore-auto-dns", servers ? "yes" : "no");
            } else if (previous === "manual" && original[dns.key]) {
                result.push(dns.key, "", family + ".ignore-auto-dns", "no");
            }
        }
        const macKey = "802-11-wireless.cloned-mac-address";
        if (privacy && privacy !== original[macKey])
            result.push(macKey, privacy);
        return result;
    }

    SettingsChoice {
        title: qsTr("IP settings")
        value: root.method
        options: [
            {
                value: "auto",
                label: qsTr("DHCP")
            },
            {
                value: "manual",
                label: qsTr("Static")
            }
        ]
        onAccepted: value => root.method = value
    }
    CollapseArea {
        expanded: root.manual
        WifiInputRow {
            id: v4
            key: "ipv4.addresses"
            title: qsTr("IPv4 address")
            hint: "192.168.1.50/24"
            guidance: !text.trim() && !v6.text.trim() ? qsTr("Enter an IPv4 or IPv6 address with a prefix") :
                                                        ""
            invalid: !Address.validAddresses(text, false) || (!text.trim() && !v6.text.trim())
        }
        WifiInputRow {
            id: gw4
            key: "ipv4.gateway"
            title: qsTr("IPv4 gateway")
            visible: !!v4.text.trim()
            invalid: visible && !!text.trim() && !Address.validIp(text.trim(), false)
        }
        WifiInputRow {
            id: v6
            key: "ipv6.addresses"
            title: qsTr("IPv6 address")
            hint: "2001:db8::2/64"
            invalid: !Address.validAddresses(text, true)
        }
        WifiInputRow {
            id: gw6
            key: "ipv6.gateway"
            title: qsTr("IPv6 gateway")
            visible: !!v6.text.trim()
            invalid: visible && !!text.trim() && !Address.validIp(text.trim(), true)
        }
        WifiInputRow {
            id: dns4
            key: "ipv4.dns"
            title: qsTr("IPv4 DNS")
            invalid: !Address.entries(text).every(value => Address.validIp(value, false))
        }
        WifiInputRow {
            id: dns6
            key: "ipv6.dns"
            title: qsTr("IPv6 DNS")
            invalid: !Address.entries(text).every(value => Address.validIp(value, true))
        }
    }
    SettingsChoice {
        title: qsTr("Privacy")
        value: root.privacy
        placeholder: root.privacy || qsTr("System default")
        options: [
            {
                value: "random",
                label: qsTr("Use randomized MAC address")
            },
            {
                value: "permanent",
                label: qsTr("Use device MAC address")
            }
        ]
        onAccepted: value => root.privacy = value
    }
}

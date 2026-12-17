pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root
    signal returnRequested
    readonly property bool editable: !HotspotService.backend.active && !HotspotService.backend.busy
    property bool presentationActive: false
    property string security: HotspotService.security
    property string band: HotspotService.band
    property bool hidden: HotspotService.hidden
    readonly property bool validName: {
        try {
            return nameField.text.length > 0 && encodeURIComponent(nameField.text).replace(/%[0-9A-F]{2}/g,
                                                                                           "x").length <= 32;
        } catch (e) {
            return false;
        }
    }
    readonly property bool validPassword: /^[ -~]{8,63}$/.test(password.text)
    onPresentationActiveChanged: if (!presentationActive) {
                                     password.clear();
                                     password.passwordVisible = false;
                                 }
    function save() {
        if (!editable || !validName || !validPassword)
            return;
        HotspotService.ssid = nameField.text;
        HotspotService.password = password.text;
        HotspotService.security = security;
        HotspotService.band = band;
        HotspotService.hidden = hidden;
        if (HotspotService.startAfterSave) {
            HotspotService.startAfterSave = false;
            HotspotService.start();
        }
        root.returnRequested();
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !root.editable
        message: qsTr("Turn off the hotspot to edit its settings.")
    }
    SettingsListGroup {
        enabled: root.editable
        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("Hotspot name")
            supportingText: root.validName ? "" : qsTranslate("HotspotPage",
                                                              "Use a network name of 1–32 UTF-8 bytes.")
            trailing: SettingsInlineField {
                id: nameField
                Layout.preferredWidth: root.width * 0.48
                text: HotspotService.ssid
                Accessible.name: qsTr("Hotspot name")
                error: !root.validName
                onAccepted: password.forceActiveFocus()
            }
        }
        SettingsRow {
            Layout.fillWidth: true
            visible: root.editable
            title: qsTranslate("AddNetworkPage", "Password")
            supportingText: qsTranslate("HotspotPage", "Use 8–63 printable ASCII characters.")
            expandSupportingText: true
            trailing: SettingsInlineField {
                id: password
                Layout.preferredWidth: root.width * 0.48
                text: HotspotService.password
                passwordToggle: true
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
                Accessible.name: qsTranslate("AddNetworkPage", "Password")
                error: text.length > 0 && !root.validPassword
                onAccepted: root.save()
            }
        }
    }
    SettingsListGroup {
        title: qsTr("Advanced options")
        enabled: root.editable
        SettingsChoice {
            title: qsTr("Security")
            options: [
                {
                    value: "wpa-psk",
                    label: qsTr("WPA2/WPA3 Personal")
                },
                {
                    value: "sae",
                    label: qsTr("WPA3 Personal")
                }
            ]
            value: root.security
            onAccepted: value => root.security = value
        }
        SettingsChoice {
            title: qsTr("Band")
            options: [
                {
                    value: "auto",
                    label: qsTr("Automatic")
                },
                {
                    value: "bg",
                    label: qsTr("2.4 GHz")
                },
                {
                    value: "a",
                    label: qsTr("5 GHz")
                }
            ]
            value: root.band || "auto"
            onAccepted: value => root.band = value === "auto" ? "" : value
        }
        SettingsToggle {
            title: qsTranslate("AddNetworkPage", "Hidden network")
            checked: root.hidden
            onToggled: value => root.hidden = value
        }
        SettingsValue {
            title: qsTr("Wi-Fi protocol")
            value: qsTr("Automatically negotiated by the Wi-Fi driver")
        }
    }
    ActionButton {
        Layout.alignment: Qt.AlignRight
        visible: root.editable
        text: HotspotService.startAfterSave ? qsTr("Save and start") : qsTr("Save")
        filled: true
        enabled: root.validName && root.validPassword
        onClicked: root.save()
    }
}

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    property bool hiddenNetwork: false
    property bool submitting: false
    property string errorMessage: ""
    readonly property bool secure: securitySelect.value === "personal"
    readonly property int ssidBytes: utf8Length(ssidField.text)
    readonly property bool validPassword: !secure || (passwordField.text.length >= 8
                                                      && passwordField.text.length <= 63) ||
                                          /^[0-9A-Fa-f]{64}$/.test(passwordField.text)
    readonly property bool valid: ssidBytes > 0 && ssidBytes <= 32 && validPassword

    signal completed

    function utf8Length(value) {
        try {
            return encodeURIComponent(String(value || "")).replace(/%[0-9A-Fa-f]{2}|./g, "x").length;
        } catch (error) {
            return 33;
        }
    }

    function clearSensitiveData() {
        passwordField.text = "";
        passwordField.passwordVisible = false;
    }

    function resetForm() {
        root.submitting = false;
        root.errorMessage = "";
        ssidField.text = "";
        root.hiddenNetwork = false;
        securitySelect.value = "personal";
        root.clearSensitiveData();
    }

    function submit() {
        if (!root.valid || root.submitting || NetworkService.busy)
            return;
        root.errorMessage = "";
        root.submitting = true;
        NetworkService.addWifiNetwork(ssidField.text, root.hiddenNetwork, root.secure, root.secure
                                      ? passwordField.text : "");
    }

    Component.onDestruction: root.clearSensitiveData()

    Connections {
        function onAddWifiFinished(success, result, errorMessage) {
            if (!root.submitting)
                return;

            root.submitting = false;
            if (success) {
                root.resetForm();
                root.completed();
            } else {
                root.errorMessage = errorMessage;
            }
        }

        target: NetworkService
    }

    banner: InlineStatusBanner {
        visible: message.length > 0
        tone: "error"
        message: root.errorMessage
    }

    SettingsListGroup {
        title: qsTr("Network information")
        enabled: !root.submitting
        SettingsRow {
            Layout.fillWidth: true
            title: qsTr("SSID")
            trailing: SettingsInlineField {
                id: ssidField
                Layout.preferredWidth: Math.min(240, root.width * 0.48)
                Accessible.name: qsTr("SSID")
                error: root.ssidBytes > 32
            }
            supportingText: root.ssidBytes > 32 ? qsTr("SSID can be at most 32 UTF-8 bytes") : ""
        }
        SettingsToggle {
            title: qsTr("Hidden network")
            checked: root.hiddenNetwork
            onToggled: value => root.hiddenNetwork = value
        }
        SettingsChoice {
            id: securitySelect
            title: qsTr("Security type")
            value: "personal"
            options: [
                {
                    value: "personal",
                    label: qsTr("WPA/WPA2 Personal")
                },
                {
                    value: "open",
                    label: qsTr("None / Open")
                }
            ]
            onAccepted: value => {
                securitySelect.value = value;
                if (!root.secure)
                    root.clearSensitiveData();
            }
        }
        CollapseArea {
            expanded: root.secure
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Password")
                trailing: SettingsInlineField {
                    id: passwordField
                    Layout.preferredWidth: Math.min(240, root.width * 0.48)
                    passwordToggle: true
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    Accessible.name: qsTr("Password")
                    error: text.length > 0 && !root.validPassword
                    onAccepted: root.submit()
                }
            }
        }
    }
    InlineStatusBanner {
        Layout.fillWidth: true
        tone: "error"
        visible: passwordField.error
        message: qsTr("Password must be 8–63 characters or a 64-digit hexadecimal PSK")
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        InlineBusyIndicator {
            busy: root.submitting
        }
        ActionButton {
            text: qsTr("Connect and add")
            iconName: "add_link"
            filled: true
            enabled: root.valid && !root.submitting && !NetworkService.busy
            onClicked: root.submit()
        }
    }
}

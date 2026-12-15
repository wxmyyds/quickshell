pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

SettingsFormField {
    id: root

    required property string fallbackText
    required property bool editing
    required property string invalidKeyText
    required property var storeAction
    property bool configured: false
    property bool credentialsReady: false
    property bool busy: false
    property bool checking: false
    property bool statusError: false
    property bool saving: false
    property string failure: ""
    readonly property bool writable: editing && credentialsReady && !checking && !busy && !saving

    function applyApiKey() {
        if (!writable)
            return;
        const value = text.trim();
        if (value.length < 16) {
            failure = invalidKeyText;
            forceActiveFocus();
            return;
        }
        failure = "";
        saving = true;
        const result = storeAction(value);
        if (!result?.ok || !result.pending)
            completeOperation(!!result?.ok, result?.message || "");
    }

    function completeOperation(success, message) {
        if (!saving)
            return;
        saving = false;
        if (success)
            clear();
        else
            failure = message || qsTr("Could not save the API key");
    }

    Layout.fillWidth: true
    placeholderText: checking ? qsTr("Checking") : configured ? qsTr("Key saved") : ""
    supportingText: credentialsReady && !configured ? fallbackText : ""
    errorText: failure || (statusError ? qsTr("Could not read key") : "")
    readOnly: !writable
    echoMode: TextInput.Password
    passwordCharacter: "●"
    passwordMaskDelay: 2000
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
    maximumLength: 128
    onTextEdited: failure = ""
    onAccepted: applyApiKey()
    onEditingChanged: {
        if (!editing) {
            focus = false;
            clear();
            failure = "";
        }
    }
    trailingContentWidth: Metrics.controlHeightXL + Metrics.spacingM
    trailingContent: Component {
        Item {
            ActionButton {
                anchors.fill: parent
                text: qsTr("Save")
                enabled: root.writable && root.text.trim().length > 0
                visible: !root.saving && !root.checking
                Accessible.description: qsTr("Save securely in the system keyring")
                onClicked: root.applyApiKey()
            }
            InlineBusyIndicator {
                anchors.centerIn: parent
                busy: root.saving || root.checking
            }
        }
    }
}

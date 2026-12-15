import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

SettingsRow {
    id: root
    required property string key
    property string hint: ""
    property alias text: field.text
    property bool invalid: false
    property string guidance: ""
    Layout.fillWidth: true
    interactive: true
    onClicked: field.forceActiveFocus()
    supportingText: invalid && field.text.length ? qsTr("Check the address format") : guidance
    trailing: SettingsInlineField {
        id: field
        Layout.preferredWidth: root.width * 0.54
        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferLowercase
        Accessible.name: root.title
        placeholderText: root.hint
        error: root.invalid && text.length > 0
    }
}

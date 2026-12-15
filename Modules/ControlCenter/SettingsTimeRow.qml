import QtQuick
import QtQuick.Layouts
import qs.Widgets.common

SettingsRow {
    id: timeRow
    required property bool inlineEditor
    required property string timeText
    signal edited(string value)

    Layout.fillWidth: true
    trailing: Loader {
        Layout.preferredWidth: 140
        Layout.minimumWidth: 140
        Layout.maximumWidth: 140
        sourceComponent: timeRow.inlineEditor ? settingsEditor : panelEditor

        RegularExpressionValidator {
            id: timeValidator
            regularExpression: /([01][0-9]|2[0-3]):[0-5][0-9]/
        }
        Component {
            id: settingsEditor
            SettingsInlineField {
                Accessible.name: timeRow.title
                text: timeRow.timeText
                validator: timeValidator
                onEditingFinished: timeRow.edited(text)
            }
        }
        Component {
            id: panelEditor
            OutlinedTextField {
                Accessible.name: timeRow.title
                text: timeRow.timeText
                validator: timeValidator
                onEditingFinished: timeRow.edited(text)
            }
        }
    }
}

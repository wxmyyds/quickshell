import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common

SliderRow {
    id: root
    property real from: 0
    property real to: 1
    property real stepSize: 1
    property int precision: 0
    property var value: null
    property bool nullable: false
    property bool inlineEditor: true
    signal moved(var value)

    function commit(field) {
        if (field.acceptableInput && isFinite(Number(field.text)) && Number(field.text) !== root.value)
            root.moved(Number(field.text));
    }
    function clearIfEmpty(field) {
        if (!field.activeFocus && root.nullable && field.text === "" && root.value != null)
            root.moved(null);
    }

    trailing: Loader {
        id: editor
        readonly property string valueText: root.value == null ? "" : String(Number(Number(root.value).toFixed(
                                                                                        root.precision)))
        Layout.preferredWidth: 132
        sourceComponent: root.inlineEditor ? settingsEditor : panelEditor
        DoubleValidator {
            id: numberValidator
            bottom: root.from
            top: root.to
            decimals: root.precision
            notation: DoubleValidator.StandardNotation
            locale: "C"
        }
        Component {
            id: settingsEditor
            SettingsInlineField {
                id: settingsField
                Accessible.name: root.title
                text: editor.valueText
                validator: numberValidator
                error: !acceptableInput && !(root.nullable && text === "")
                onEditingFinished: root.commit(settingsField)
                onActiveFocusChanged: root.clearIfEmpty(settingsField)
            }
        }
        Component {
            id: panelEditor
            MaterialTextField {
                id: panelField
                compact: true
                Accessible.name: root.title
                text: editor.valueText
                validator: numberValidator
                error: !acceptableInput && !(root.nullable && text === "")
                onEditingFinished: root.commit(panelField)
                onActiveFocusChanged: root.clearIfEmpty(panelField)
            }
        }
    }
    MaterialSplitSlider {
        Layout.fillWidth: true
        configuration: MaterialSplitSlider.Configuration.S
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value ?? 0
        tooltipContent: Number(value).toFixed(root.precision)
        Accessible.name: root.title
        onMoved: root.moved(Number(value.toFixed(root.precision)))
    }
}

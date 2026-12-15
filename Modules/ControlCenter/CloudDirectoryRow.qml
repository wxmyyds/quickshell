pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Widgets.common

SettingsRow {
    id: root
    required property string directory
    signal committed(string path)
    function cloudRootError(value) {
        const raw = String(value || "").trim();
        if (raw.indexOf(":") >= 0)
            return qsTranslate("AdvancedPage",
                               "Enter a relative directory inside the remote; do not include a remote name or colon");

        const relative = raw.replace(/^\/+|\/+$/g, "");
        if (relative === "." || relative === "..")
            return qsTranslate("AdvancedPage", "Enter a valid remote directory");

        return "";
    }

    Layout.fillWidth: true
    supportingText: cloudRootError(field.text)
    trailing: SettingsInlineField {
        id: field
        Layout.preferredWidth: Math.min(240, root.width * 0.48)
        Accessible.name: root.title
        text: "/" + root.directory
        error: root.supportingText !== ""
        onEditingFinished: {
            if (error || text === "/" + root.directory)
                return;
            root.committed(text);
            text = Qt.binding(() => "/" + root.directory);
        }
    }
}

import QtQuick

SettingsChoice {
    property var cursorThemes: []
    property string currentCursorTheme: ""

    title: qsTr("Cursor theme")
    options: cursorThemes
    value: currentCursorTheme
    placeholder: qsTr("Choose cursor theme")
}

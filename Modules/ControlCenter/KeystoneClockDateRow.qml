import qs.Services

SettingsToggle {
    title: qsTr("Hide date")
    checked: PersonalizationConfig.keystoneHideDate
    onToggled: value => PersonalizationConfig.setKeystoneHideDate(value)
}

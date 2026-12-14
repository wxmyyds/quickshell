import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Window
import qs.Common
import qs.Services
import qs.Components
import qs.Widgets.common

StyledFlickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: contentColumn.y + contentColumn.implicitHeight + 24

    readonly property real pageContentWidth: Math.min(600, Math.max(0, width - 48))

    component Section: SettingsSection {
        Layout.fillWidth: true
        flat: true
        contentSpacing: 10
    }

    component SearchSelectSettingRow: Item {
        id: selectRow

        property string title: ""
        property string description: ""
        property var options: []
        property string value: ""
        property string placeholder: ""
        property string textRole: "label"
        property string valueRole: "value"
        property int fieldWidth: 240

        signal accepted(string value)

        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(58, selectLabelColumn.implicitHeight + 16)

        RowLayout {
            anchors.fill: parent
            spacing: 16

            Column {
                id: selectLabelColumn

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                Text {
                    width: parent.width
                    text: selectRow.title
                    color: Appearance.colors.colOnSurface
                    font.family: Fonts.ui
                    font.pixelSize: 15
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: selectRow.description
                    color: Appearance.colors.colSubtext
                    font.family: Fonts.ui
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    visible: text !== ""
                }
            }

            SearchSelectMenuField {
                closeOnAccept: false
                Layout.preferredWidth: Math.min(selectRow.fieldWidth, selectRow.width * 0.55)
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                options: selectRow.options
                value: selectRow.value
                placeholder: selectRow.placeholder
                textRole: selectRow.textRole
                valueRole: selectRow.valueRole
                onAccepted: value => selectRow.accepted(value)
            }
        }
    }

    component ToggleSettingRow: Item {
        id: toggleRow

        property string title: ""
        property string description: ""
        property bool checked: false

        signal toggled(bool checked)

        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(58, toggleLabelColumn.implicitHeight + 16)

        RowLayout {
            anchors.fill: parent
            spacing: 16

            Column {
                id: toggleLabelColumn
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                Text {
                    width: parent.width
                    text: toggleRow.title
                    color: Appearance.colors.colOnSurface
                    font.family: Fonts.ui
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }

                Text {
                    width: parent.width
                    text: toggleRow.description
                    color: Appearance.colors.colSubtext
                    font.family: Fonts.ui
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    visible: text !== ""
                }
            }

            StyledSwitch {
                Layout.alignment: Qt.AlignVCenter
                checked: toggleRow.checked
                onToggled: toggleRow.toggled(checked)
            }
        }
    }

    component SliderSettingRow: ColumnLayout {
        id: sliderRow

        property string title: ""
        property string description: ""
        property real value: 0
        property real from: 0
        property real to: 1
        property real stepSize: 1
        property string suffix: ""

        signal moved(real value)

        Layout.fillWidth: true
        spacing: 6

        function formatValue(displayValue) {
            return Math.round(displayValue).toString() + (suffix !== "" ? " " + suffix : "");
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Text {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: sliderRow.title
                color: Appearance.colors.colOnSurface
                font.family: Fonts.ui
                font.pixelSize: 15
                font.weight: Font.Medium
            }

            Text {
                Layout.alignment: Qt.AlignVCenter
                text: sliderRow.formatValue(sliderRow.value)
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Fonts.numeric
                font.pixelSize: Typography.bodyMedium.pixelSize
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
            }
        }

        Text {
            Layout.fillWidth: true
            text: sliderRow.description
            color: Appearance.colors.colSubtext
            font.family: Fonts.ui
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            visible: text !== ""
        }

        MaterialSlider {
            id: settingSlider

            Layout.fillWidth: true
            Layout.preferredHeight: 72
            from: sliderRow.from
            to: sliderRow.to
            stepSize: sliderRow.stepSize
            value: sliderRow.value
            accessibleName: sliderRow.title
            valueFormatter: sliderValue => Math.round(sliderValue).toString() + sliderRow.suffix
            onMoved: value => sliderRow.moved(Math.round(value))
        }
    }

    ColumnLayout {
        id: contentColumn
        width: root.pageContentWidth
        x: Math.max(24, (root.width - width) / 2)
        y: 28
        spacing: 30

        NiriSetupPrompt {
            Layout.fillWidth: true
            title: qsTr("Cursor integration")
            description: qsTr("Create or connect the Clavis cursor configuration.")
            integrationState: NiriConfigService.state("cursor")
            busy: NiriConfigService.busy && NiriConfigService.activeFeature === "cursor"
            blocked: NiriConfigService.busy
            error: NiriConfigService.error
            onSetupRequested: NiriConfigService.setup("cursor")
        }

        Section {
            id: searchSection0
            title: searchAnchor0.title
            SettingsSearchAnchor {
                id: searchAnchor0
                target: searchSection0
                declaration:
                    '{"id":"theme.section.theme-color-scheme","route":"theme","title":"Color style","context":"ThemePage","icon":"palette","aliases":["Theme color scheme"]}'
            }
            iconName: "colors"
            contentSpacing: Appearance.list.gap

            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Theme mode")
                trailing: SearchSelectMenuField {
                    Layout.preferredWidth: 220
                    options: [
                        {
                            value: "light",
                            label: qsTr("Light")
                        },
                        {
                            value: "dark",
                            label: qsTr("Dark")
                        }
                    ]
                    value: PersonalizationConfig.themeMode
                    closeOnAccept: true
                    Accessible.name: qsTr("Theme mode")
                    onAccepted: value => ThemeService.setThemeMode(value)
                }
            }

            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Color style")

                trailing: SearchSelectMenuField {
                    Layout.preferredWidth: 220
                    options: PersonalizationConfig.themeSchemes
                    value: PersonalizationConfig.themeScheme
                    closeOnAccept: true
                    onAccepted: value => ThemeService.setThemeScheme(value)
                }
            }

            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Color spec")

                trailing: SearchSelectMenuField {
                    Layout.preferredWidth: 220
                    options: PersonalizationConfig.colorSpecs
                    value: PersonalizationConfig.effectiveColorSpec(PersonalizationConfig.themeScheme)
                    enabled: PersonalizationConfig.supportsColorSpec(PersonalizationConfig.themeScheme,
                                                                     "2025")
                    closeOnAccept: true
                    onAccepted: value => ThemeService.setColorSpec(value)
                }
            }
        }

        Section {
            id: searchSection1
            title: searchAnchor1.title
            SettingsSearchAnchor {
                id: searchAnchor1
                target: searchSection1
                declaration:
                    '{"id":"theme.section.super-key-appearance","route":"theme","title":"Super key appearance","context":"ThemePage","icon":"palette","aliases":[]}'
            }
            iconName: "keyboard"
            Flow {
                Layout.fillWidth: true
                spacing: Metrics.spacingS
                Repeater {
                    model: PersonalizationConfig.superKeyStyles
                    delegate: RippleButton {
                        id: superChoice
                        required property var modelData
                        implicitWidth: 84
                        implicitHeight: 56
                        buttonRadius: Appearance.rounding.small
                        containerColor: PersonalizationConfig.superKeyStyle === modelData.value
                                        ? Appearance.colors.colSecondaryContainer :
                                          Appearance.colors.colLayer2
                        hoverStateLayerOpacity: 0.08
                        pressedStateLayerOpacity: 0.12
                        focusStateLayerOpacity: 0.12
                        Accessible.name: modelData.label
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: PersonalizationConfig.superKeyStyle === modelData.value
                        onClicked: PersonalizationConfig.setValue("superKeyStyle", modelData.value)
                        contentItem: Item {
                            ShortcutKeycap {
                                anchors.centerIn: parent
                                keyText: "Super"
                                superStyle: superChoice.modelData.value
                            }
                        }
                        StyledToolTip {
                            text: parent.modelData.label
                            visible: parent.hovered
                        }
                    }
                }
            }
        }

        Section {
            id: searchSection2
            title: searchAnchor2.title
            SettingsSearchAnchor {
                id: searchAnchor2
                target: searchSection2
                declaration:
                    '{"id":"theme.section.lock-screen","route":"theme","title":"Lock screen","context":"ThemePage","icon":"palette","aliases":[]}'
            }
            iconName: "lock"

            SearchSelectMenuField {
                closeOnAccept: true
                Layout.preferredWidth: 240
                Layout.preferredHeight: 40
                options: PersonalizationConfig.lockScreenStyles
                value: PersonalizationConfig.lockScreenStyle
                textRole: "label"
                valueRole: "value"
                onAccepted: value => PersonalizationConfig.setLockScreenStyle(value)
            }
        }

        Section {
            id: searchSection3
            title: searchAnchor3.title
            SettingsSearchAnchor {
                id: searchAnchor3
                target: searchSection3
                declaration:
                    '{"id":"theme.section.cursor-theme","route":"theme","title":"Cursor theme","context":"ThemePage","icon":"palette","aliases":[]}'
            }
            iconName: "mouse"

            CursorThemeSelect {
                enabled: NiriConfigService.ready("cursor")
                cursorThemes: ThemeService.availableCursorThemes
                currentCursorTheme: PersonalizationConfig.cursorTheme
                onAccepted: value => ThemeService.setCursorTheme(value)
            }

            InlineStatusBanner {
                Layout.fillWidth: true
                visible: ThemeService.cursorLastError !== ""
                tone: "error"
                message: ThemeService.cursorLastError
            }

            SliderSettingRow {
                enabled: NiriConfigService.ready("cursor")
                title: qsTr("Cursor size")
                from: 12
                to: 128
                stepSize: 1
                suffix: qsTr("pixels")
                value: PersonalizationConfig.cursorSize
                onMoved: value => ThemeService.setCursorSize(Math.round(value))
            }

            ToggleSettingRow {
                enabled: NiriConfigService.ready("cursor")
                title: qsTr("Hide while typing")
                checked: PersonalizationConfig.cursorHideWhenTyping
                onToggled: checked => ThemeService.setCursorHideWhenTyping(checked)
            }

            SliderSettingRow {
                enabled: NiriConfigService.ready("cursor")
                title: qsTr("Hide after timeout")
                description: qsTr("Hide the cursor after inactivity; 0 disables this")
                from: 0
                to: 5000
                stepSize: 100
                suffix: qsTr("milliseconds")
                value: PersonalizationConfig.cursorHideAfterInactiveMs
                onMoved: value => ThemeService.setCursorHideAfterInactiveMs(Math.round(value))
            }
        }

        Section {
            id: searchSection4
            title: searchAnchor4.title
            SettingsSearchAnchor {
                id: searchAnchor4
                target: searchSection4
                declaration:
                    '{"id":"theme.section.icon-theme","route":"theme","title":"Icon theme","context":"ThemePage","icon":"palette","aliases":[]}'
            }
            iconName: "interests"

            SearchSelectSettingRow {
                title: qsTr("Icon theme")
                options: ThemeService.availableIconThemes
                value: PersonalizationConfig.iconTheme
                placeholder: qsTr("Choose icon theme")
                onAccepted: value => ThemeService.setIconTheme(value)
            }
        }

        Section {
            id: searchSection5
            title: searchAnchor5.title
            SettingsSearchAnchor {
                id: searchAnchor5
                target: searchSection5
                declaration:
                    '{"id":"theme.section.fonts","route":"theme","title":"Fonts","context":"ThemePage","icon":"palette","aliases":[]}'
            }
            iconName: "text_format"

            SearchSelectSettingRow {
                title: qsTr("UI font")
                description: qsTr("Regular headings, body text, and controls")
                options: FontService.fontOptions
                value: PersonalizationConfig.uiFontFamily
                placeholder: qsTr("Select UI font")
                fieldWidth: 280
                onAccepted: value => PersonalizationConfig.setFontFamily("ui", value)
            }

            SearchSelectSettingRow {
                title: qsTr("Monospace font")
                description: qsTr("Commands, paths, and technical information")
                options: FontService.fontOptions
                value: PersonalizationConfig.monoFontFamily
                placeholder: qsTr("Select monospace font")
                fieldWidth: 280
                onAccepted: value => PersonalizationConfig.setFontFamily("mono", value)
            }

            SearchSelectSettingRow {
                title: qsTr("Numeric font")
                description: qsTr("Time, percentages, and system values")
                options: FontService.fontOptions
                value: PersonalizationConfig.numericFontFamily
                placeholder: qsTr("Select numeric font")
                fieldWidth: 280
                onAccepted: value => PersonalizationConfig.setFontFamily("numeric", value)
            }

            SearchSelectSettingRow {
                title: qsTr("Expressive font")
                description: qsTr("Expressive visual components such as weather")
                options: FontService.fontOptions
                value: PersonalizationConfig.expressiveFontFamily
                placeholder: qsTr("Select expressive font")
                fieldWidth: 280
                onAccepted: value => PersonalizationConfig.setFontFamily("expressive", value)
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
        }
    }
}

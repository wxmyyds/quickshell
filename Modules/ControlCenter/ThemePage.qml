import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    readonly property string pageTitle: qsTr("Theme")

    Component.onCompleted: ThemeService.refreshCursorIntegrationState()

    SettingsSearchAnchor {
        id: searchAnchor0
        target: colorGroup
        declaration:
            '{"id":"theme.section.theme-color-scheme","route":"theme","title":"Color style","context":"ThemePage","icon":"palette","aliases":["Theme color scheme"]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor1
        target: keyboardGroup
        declaration:
            '{"id":"theme.section.super-key-appearance","route":"theme","title":"Super key appearance","context":"ThemePage","icon":"palette","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor3
        target: cursorGroup
        declaration:
            '{"id":"theme.section.cursor-theme","route":"theme","title":"Cursor theme","context":"ThemePage","icon":"palette","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor4
        target: iconTheme
        declaration:
            '{"id":"theme.section.icon-theme","route":"theme","title":"Icon theme","context":"ThemePage","icon":"palette","aliases":[]}'
    }
    SettingsSearchAnchor {
        id: searchAnchor5
        target: uiFont
        declaration:
            '{"id":"theme.section.fonts","route":"theme","title":"Fonts","context":"ThemePage","icon":"palette","aliases":[]}'
    }

    SettingsListGroup {
        title: qsTr("Appearance")

        SettingsChoice {
            title: qsTr("Theme mode")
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
            onAccepted: value => ThemeService.setThemeMode(value)
        }
    }

    SettingsListGroup {
        id: colorGroup
        title: qsTr("Colors")

        SettingsChoice {
            title: searchAnchor0.title
            options: PersonalizationConfig.themeSchemes
            value: PersonalizationConfig.themeScheme
            onAccepted: value => ThemeService.setThemeScheme(value)
        }

        SettingsChoice {
            title: qsTr("Color spec")
            enabled: PersonalizationConfig.supportsColorSpec(PersonalizationConfig.themeScheme, "2025")
            options: PersonalizationConfig.colorSpecs
            value: PersonalizationConfig.effectiveColorSpec(PersonalizationConfig.themeScheme)
            onAccepted: value => ThemeService.setColorSpec(value)
        }
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: message.length > 0
        tone: "error"
        message: ThemeService.generationError
    }

    SettingsListGroup {
        id: keyboardGroup
        title: qsTr("Keyboard")

        SettingsChoice {
            title: qsTr("Super key style")
            options: PersonalizationConfig.superKeyStyles
            leadingDelegate: SuperKeyStyleIcon {}
            value: PersonalizationConfig.superKeyStyle
            onAccepted: value => PersonalizationConfig.setValue("superKeyStyle", value)
        }
    }

    NiriSetupPrompt {
        id: cursorSetup
        Layout.fillWidth: true
        title: qsTr("Cursor integration")
        description: qsTr("Create or connect the Clavis cursor configuration.")
        integrationState: NiriConfigService.state("cursor")
        busy: ThemeService.cursorSyncBusy
        blocked: NiriConfigService.busy
        error: ThemeService.cursorLastError
        onSetupRequested: NiriConfigService.setup("cursor")
    }

    InlineStatusBanner {
        Layout.fillWidth: true
        visible: !cursorSetup.visible && message.length > 0
        tone: "error"
        message: ThemeService.cursorLastError
    }

    SettingsListGroup {
        id: cursorGroup
        title: qsTr("Cursor")
        enabled: ThemeService.cursorIntegrationReady

        CursorThemeSelect {
            cursorThemes: ThemeService.availableCursorThemes
            currentCursorTheme: PersonalizationConfig.cursorTheme
            onAccepted: value => ThemeService.setCursorTheme(value)
        }

        SettingsSlider {
            title: qsTr("Cursor size (px)")
            from: 12
            to: 128
            stepSize: 1
            value: PersonalizationConfig.cursorSize
            onMoved: value => ThemeService.setCursorSize(Math.round(value))
        }

        SettingsToggle {
            title: qsTr("Hide while typing")
            checked: PersonalizationConfig.cursorHideWhenTyping
            onToggled: value => ThemeService.setCursorHideWhenTyping(value)
        }

        SettingsSlider {
            title: qsTr("Hide after timeout (ms, 0 to disable)")
            from: 0
            to: 5000
            stepSize: 100
            value: PersonalizationConfig.cursorHideAfterInactiveMs
            onMoved: value => ThemeService.setCursorHideAfterInactiveMs(Math.round(value))
        }
    }

    SettingsListGroup {
        title: qsTr("Icons and fonts")

        SettingsChoice {
            id: iconTheme
            title: searchAnchor4.title
            options: ThemeService.availableIconThemes
            value: PersonalizationConfig.iconTheme
            placeholder: qsTr("Choose icon theme")
            onAccepted: value => ThemeService.setIconTheme(value)
        }

        SettingsChoice {
            id: uiFont
            title: qsTr("UI font")
            supportingText: qsTr("Regular headings, body text, and controls")
            options: FontService.fontOptions
            value: PersonalizationConfig.uiFontFamily
            placeholder: qsTr("Select UI font")
            onAccepted: value => PersonalizationConfig.setFontFamily("ui", value)
        }

        SettingsChoice {
            title: qsTr("Monospace font")
            supportingText: qsTr("Commands, paths, and technical information")
            options: FontService.fontOptions
            value: PersonalizationConfig.monoFontFamily
            placeholder: qsTr("Select monospace font")
            onAccepted: value => PersonalizationConfig.setFontFamily("mono", value)
        }

        SettingsChoice {
            title: qsTr("Numeric font")
            supportingText: qsTr("Time, percentages, and system values")
            options: FontService.fontOptions
            value: PersonalizationConfig.numericFontFamily
            placeholder: qsTr("Select numeric font")
            onAccepted: value => PersonalizationConfig.setFontFamily("numeric", value)
        }

        SettingsChoice {
            title: qsTr("Expressive font")
            supportingText: qsTr("Expressive visual components such as weather")
            options: FontService.fontOptions
            value: PersonalizationConfig.expressiveFontFamily
            placeholder: qsTr("Select expressive font")
            onAccepted: value => PersonalizationConfig.setFontFamily("expressive", value)
        }
    }
}

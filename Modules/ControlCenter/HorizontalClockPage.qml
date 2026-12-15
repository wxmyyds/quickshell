pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListPage {
    id: root

    readonly property real pageContentWidth: width
    property string selectedDigit: "h0"
    property string customColorDraft: ""
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property string hourDigits: String(UiPreferences.useTwelveHourClock ? (clock.date.getHours()
                                                                                    % 12 || 12) :
                                                                                   clock.date.getHours(
                                                                                       )).padStart(2, "0")
    readonly property string minuteDigits: String(clock.date.getMinutes()).padStart(2, "0")

    function selectedDigitData() {
        return PersonalizationConfig.horizontalClockDigit(root.selectedDigit);
    }

    function selectedDigitCustomColor() {
        return String(root.selectedDigitData()?.customColor || "");
    }

    function selectedDigitThemeColor() {
        return root.selectedDigitData().colorRole === "inversePrimary"
                ? Appearance.colors.colInversePrimary.toString() : Appearance.colors.colPrimary.toString();
    }

    function updateCustomColorDraft() {
        root.customColorDraft = root.selectedDigitCustomColor();
        if (customColorField)
            customColorField.text = root.customColorDraft;
    }

    Component.onCompleted: root.updateCustomColorDraft()
    onSelectedDigitChanged: root.updateCustomColorDraft()
    Connections {
        target: PersonalizationConfig
        function onHorizontalClockDigitsChanged() {
            if (!customColorField.activeFocus)
                root.updateCustomColorDraft();
        }
    }

    KeystoneSection {
        id: searchSection0
        title: searchAnchor0.title
        SettingsSearchAnchor {
            id: searchAnchor0
            target: searchSection0
            declaration:
                '{"id":"keystone.horizontal-clock.section.horizontal-clock-style","route":"keystone.horizontal-clock","title":"Horizontal clock style","context":"HorizontalClockPage","icon":"schedule","aliases":[]}'
        }

        ClockSliderSetting {
            title: qsTr("Font size")
            from: 16
            to: 28
            value: PersonalizationConfig.horizontalClockFontSize
            onMoved: value => PersonalizationConfig.setHorizontalClockFontSize(value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockFontSize(value, true)
        }

        ClockSliderSetting {
            title: qsTr("Weight")
            axisTag: "wght"
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }

        ClockSliderSetting {
            title: qsTr("Width")
            axisTag: "wdth"
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }

        ClockSliderSetting {
            title: qsTr("Optical size")
            axisTag: "opsz"
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }

        ClockSliderSetting {
            title: qsTr("Grade")
            axisTag: "GRAD"
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }

        ClockSliderSetting {
            title: qsTr("Roundness")
            axisTag: "ROND"
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }

        ClockSliderSetting {
            title: qsTr("Slant")
            axisTag: "slnt"
            discrete: true
            from: PersonalizationConfig.horizontalClockAxisMinimums[axisTag]
            to: PersonalizationConfig.horizontalClockAxisMaximums[axisTag]
            value: PersonalizationConfig.horizontalClockAxes[axisTag]
            onMoved: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockAxis(axisTag, value, true)
        }
    }

    KeystoneSection {
        title: qsTr("Position and color")

        SettingsRow {
            id: digitRow
            Layout.fillWidth: true
            title: qsTr("Current digit")
            trailing: StyledButtonGroup {
                currentValue: root.selectedDigit
                horizontalPadding: Metrics.spacingS
                buttonMinWidth: Math.min(Metrics.controlHeightM, Math.max(Metrics.iconM, Math.floor((digitRow.width
                                                                                                     - 165) / 7)))
                buttonHeight: Metrics.controlHeightM
                model: [
                    {
                        value: "h0",
                        label: root.hourDigits[0],
                        tooltip: qsTr("Hour tens")
                    },
                    {
                        value: "h1",
                        label: root.hourDigits[1],
                        tooltip: qsTr("Hour ones")
                    },
                    {
                        value: "separator",
                        label: ":"
                    },
                    {
                        value: "m0",
                        label: root.minuteDigits[0],
                        tooltip: qsTr("Minute tens")
                    },
                    {
                        value: "m1",
                        label: root.minuteDigits[1],
                        tooltip: qsTr("Minute ones")
                    },
                    {
                        value: "ap",
                        label: clock.date.getHours() >= 12 ? "P" : "A"
                    },
                    {
                        value: "periodM",
                        label: "M"
                    }
                ]
                onValueSelected: value => root.selectedDigit = value
            }
        }

        SettingsChoice {
            title: qsTr("Color")
            supportingText: qsTr("Default theme colors follow the theme")
            options: [
                {
                    value: "primary",
                    label: qsTr("Primary")
                },
                {
                    value: "inversePrimary",
                    label: qsTr("Inverse")
                },
                {
                    value: "custom",
                    label: qsTr("Custom")
                }
            ]
            value: root.selectedDigitData().colorRole
            onAccepted: role => {
                const saved = root.selectedDigitCustomColor();
                const color = role === "custom" ? saved || root.selectedDigitThemeColor() : saved;
                PersonalizationConfig.setHorizontalClockDigitColor(root.selectedDigit, role, color, true);
            }
        }

        CollapseArea {
            expanded: root.selectedDigitData().colorRole === "custom"
            SettingsRow {
                id: colorRow
                Layout.fillWidth: true
                title: qsTr("Custom color")
                trailing: SettingsInlineField {
                    id: customColorField
                    Layout.preferredWidth: Math.min(240, colorRow.width * 0.48)
                    Accessible.name: colorRow.title
                    placeholderText: qsTr("#RRGGBB or #RRGGBBAA")
                    validator: RegularExpressionValidator {
                        regularExpression: /#[a-fA-F0-9]{6}([a-fA-F0-9]{2})?/
                    }
                    error: text.length > 0 && !acceptableInput
                    onTextEdited: root.customColorDraft = text
                    onEditingFinished: {
                        if (acceptableInput && text !== root.selectedDigitCustomColor())
                            PersonalizationConfig.setHorizontalClockDigitColor(root.selectedDigit, "custom",
                                                                               text, true);
                    }
                    onActiveFocusChanged: if (!activeFocus && !acceptableInput)
                                              root.updateCustomColorDraft()
                }
            }
        }

        ClockSliderSetting {
            title: qsTr("X offset")
            axisTag: "x"
            discrete: true
            from: -8
            to: 8
            value: root.selectedDigitData().x
            onMoved: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit, "x",
                                                                                 value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit, "x",
                                                                                     value, true)
        }

        ClockSliderSetting {
            title: qsTr("Y offset")
            axisTag: "y"
            discrete: true
            from: -6
            to: 6
            value: root.selectedDigitData().y
            onMoved: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit, "y",
                                                                                 value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit, "y",
                                                                                     value, true)
        }

        ClockSliderSetting {
            title: qsTr("Rotation")
            axisTag: "rotation"
            suffix: "°"
            from: -12
            to: 12
            value: root.selectedDigitData().rotation
            onMoved: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit,
                                                                                 "rotation", value, false)
            onCommitted: value => PersonalizationConfig.setHorizontalClockDigitValue(root.selectedDigit,
                                                                                     "rotation", value, true)
        }
    }
}

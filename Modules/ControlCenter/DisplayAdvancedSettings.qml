import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

SettingsListGroup {
    id: root
    property var row: null
    readonly property var settings: row ? row.settings : ({})
    title: qsTr("Advanced settings")
    readonly property var defaultWidth: settings["default-column-width"]?.[0] || null
    readonly property var widths: settings["preset-column-widths"] || []
    function edit(key, value) {
        if (row && enabled)
            DisplayConfigService.edit(row.key, key, value);
    }
    function setWidth(index, kind, value) {
        const widths = index < 0 ? [] : root.widths.slice();
        if (kind === "inherit")
            widths.splice(index, 1);
        else
            widths[Math.max(0, index)] = {
                kind,
                value: value ?? (kind === "fixed" ? 800 : 0.5)
            };
        edit(index < 0 ? "default-column-width" : "preset-column-widths", widths.length ? widths : null);
    }
    SettingsToggle {
        title: qsTr("Focus at Startup")
        checked: root.settings.focusAtStartup === true
        onToggled: value => root.edit("focusAtStartup", value ? true : null)
    }
    SettingsChoice {
        Layout.fillWidth: true
        title: qsTr("Overview corners")
        options: [
            {
                value: "inherit",
                label: qsTr("Inherit")
            },
            {
                value: "off",
                label: qsTr("Off")
            },
            {
                value: "custom",
                label: qsTr("Select corners")
            }
        ]
        value: !root.settings.hotCorners ? "inherit" : root.settings.hotCorners.indexOf("off") >= 0 ? "off" :
                                                                                                      "custom"

        onAccepted: kind => {
            if (kind !== value)
                root.edit("hotCorners", kind === "inherit" ? null : kind === "off" ? ["off"] : ["top-left"]);
        }
    }

    CollapseArea {
        expanded: !!root.settings.hotCorners && !root.settings.hotCorners.includes("off")
        Repeater {
            model: [
                {
                    key: "top-left",
                    label: qsTr("Top left")
                },
                {
                    key: "top-right",
                    label: qsTr("Top right")
                },
                {
                    key: "bottom-left",
                    label: qsTr("Bottom left")
                },
                {
                    key: "bottom-right",
                    label: qsTr("Bottom right")
                }
            ]

            SettingsToggle {
                required property var modelData
                title: modelData.label
                checked: !!root.settings.hotCorners?.includes(modelData.key)
                onToggled: value => {
                    const corners = root.settings.hotCorners || [];
                    const next = value ? corners.concat([modelData.key]) : corners.filter(c => c
                                                                                               !== modelData.key);
                    root.edit("hotCorners", next.length ? next : ["off"]);
                }
            }
        }
    }
    SettingsChoice {
        title: qsTr("Window gaps")
        options: [
            {
                value: "inherit",
                label: qsTr("Inherit")
            },
            {
                value: "custom",
                label: qsTr("Custom")
            }
        ]
        value: root.settings.gaps == null ? "inherit" : "custom"
        onAccepted: value => root.edit("gaps", value === "inherit" ? null : root.settings.gaps ?? 0)
    }
    CollapseArea {
        expanded: root.settings.gaps != null
        DisplayNumberSlider {
            title: qsTr("Window gaps")
            to: 65535
            precision: 6
            value: root.settings.gaps ?? 0
            onMoved: value => root.edit("gaps", value)
        }
    }
    SettingsChoice {
        title: qsTr("Always center single column")
        options: [
            {
                value: "inherit",
                label: qsTr("Inherit")
            },
            {
                value: "on",
                label: qsTr("On")
            },
            {
                value: "off",
                label: qsTr("Off")
            }
        ]
        value: root.settings["always-center-single-column"] === undefined ? "inherit" :
                                                                            root.settings["always-center-single-column"]
                                                                            ? "on" : "off"
        onAccepted: value => root.edit("always-center-single-column", value === "inherit" ? null : value
                                                                                            === "on")

    }

    Repeater {
        model: root.widths.length + 1
        ColumnLayout {
            id: widthEditor
            required property int index
            readonly property var entry: index ? root.widths[index - 1] : root.defaultWidth
            readonly property bool pixels: entry?.kind === "fixed"
            Layout.fillWidth: true
            spacing: Appearance.list.gap
            SettingsChoice {
                title: widthEditor.index ? qsTr("Preset column width %1").arg(widthEditor.index) : qsTr(
                                               "Default column width")
                options: [
                    {
                        value: "inherit",
                        label: widthEditor.index ? qsTr("Remove column width") : qsTr("Inherit")
                    },
                    {
                        value: "proportion",
                        label: qsTr("Proportion")
                    },
                    {
                        value: "fixed",
                        label: qsTr("Pixels")
                    }
                ]
                value: widthEditor.entry?.kind || "inherit"
                onAccepted: kind => {
                    if (kind !== value)
                        root.setWidth(widthEditor.index - 1, kind);
                }
            }
            CollapseArea {
                expanded: !!widthEditor.entry
                DisplayNumberSlider {
                    title: widthEditor.pixels ? qsTr("Pixels") : qsTr("Proportion (1 = full width)")
                    from: widthEditor.pixels ? 1 : 0.01
                    to: widthEditor.pixels ? 65535 : 100
                    stepSize: widthEditor.pixels ? 1 : 0.01
                    precision: widthEditor.pixels ? 0 : 12
                    value: widthEditor.entry?.value ?? from
                    onMoved: value => {
                        if (widthEditor.entry)
                            root.setWidth(widthEditor.index - 1, widthEditor.entry.kind, value);
                    }
                }
            }
        }
    }
    SettingsRow {
        Layout.fillWidth: true
        title: qsTr("Preset column widths")
        trailing: ActionButton {
            text: qsTr("Add column width")
            onClicked: root.setWidth(root.widths.length, "proportion")
        }
    }
}

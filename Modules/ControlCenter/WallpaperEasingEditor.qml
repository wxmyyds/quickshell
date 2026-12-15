pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

GridLayout {
    id: root

    required property var parentModal
    readonly property real controlsWidth: 176
    readonly property bool compact: width < 280 + controlsWidth + columnSpacing

    Layout.fillWidth: true
    columns: compact ? 1 : 2
    columnSpacing: 20
    rowSpacing: Metrics.spacingM
    opacity: enabled ? 1 : 0.38

    function dismiss() {
        coordinateEditor.dismiss();
    }

    BezierCurveLayerEditor {
        id: coordinateEditor
        parentModal: root.parentModal
        onCurveEdited: points => WallpaperService.setTransitionBezierCurve(points)
    }

    BezierCurveEditor {
        id: editor

        Layout.preferredWidth: chartSize
        Layout.preferredHeight: implicitHeight
        Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
        chartSize: Math.min(360, Math.max(0, root.compact ? root.width : root.width - root.controlsWidth
                                                            - root.columnSpacing))
        curve: PersonalizationConfig.transitionBezierCurve
        easingMode: PersonalizationConfig.transitionEasingMode
        playDurationMs: Math.max(200, PersonalizationConfig.transitionDurationMs)
        onControlsEdited: points => WallpaperService.setTransitionBezierCurve(points)
        onEditRequested: coordinateEditor.openWithCurve(PersonalizationConfig.transitionBezierCurve)
    }

    ColumnLayout {
        Layout.preferredWidth: root.controlsWidth
        Layout.alignment: Qt.AlignTop | Qt.AlignHCenter
        spacing: Metrics.spacingM

        StyledButtonGroup {
            iconOnly: true
            buttonHeight: 38
            buttonMinWidth: 44
            horizontalPadding: 23
            currentValue: editor.playing ? "play" : ""
            model: [
                {
                    value: "play",
                    icon: editor.playing ? "pause" : "play_arrow",
                    tooltip: editor.playing ? qsTranslate("WallpaperPage", "Pause") : qsTranslate(
                                                  "WallpaperPage", "Play")
                },
                {
                    value: "reverse",
                    icon: "keyboard_double_arrow_left",
                    tooltip: qsTranslate("WallpaperPage", "Reverse")
                },
                {
                    value: "flip",
                    icon: "swap_vert",
                    tooltip: qsTranslate("WallpaperPage", "Flip"),
                    enabled: editor.editable
                }
            ]
            onValueSelected: value => {
                if (value === "play")
                    editor.togglePlayback();
                else if (value === "reverse")
                    editor.reversePlayback();
                else if (value === "flip")
                    editor.flipCurve();
            }
        }

        ActionButton {
            iconName: "edit"
            text: qsTranslate("WallpaperPage", "Edit Bézier curve")
            enabled: editor.editable
            opacity: enabled ? 1 : 0.38
            containerColor: Appearance.colors.colPrimaryContainer
            contentColor: Appearance.colors.colOnPrimaryContainer
            onClicked: editor.openCoordinateEditor()
        }

        SearchSelectMenuField {
            Layout.fillWidth: true
            Layout.maximumWidth: root.controlsWidth
            valueAlignment: Text.AlignLeft
            Accessible.name: qsTranslate("WallpaperPage", "Easing curve")
            options: PersonalizationConfig.transitionEasingModes
            value: PersonalizationConfig.transitionEasingMode
            closeOnAccept: true
            onAccepted: value => WallpaperService.setTransitionEasingMode(value)
        }

        Text {
            Layout.fillWidth: true
            visible: !root.enabled
            text: qsTranslate("WallpaperPage", "The current transition does not use an easing curve.")
            color: Appearance.colors.colOnSurfaceVariant
            font.family: Fonts.ui
            font.pixelSize: Typography.bodySmall.pixelSize
            wrapMode: Text.Wrap
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Item {
    id: root

    // ---- Public API (mirrors md-search-bar) ----
    property string placeholder: ""
    property string value: ""
    // [{ label, supportingText?, icon?, payload? }]
    property var suggestions: []
    property bool expanded: false
    // SearchBarState.progress: 0 collapsed, 1 expanded. Drives the divider and
    // result-list fade the same way md-search-bar's content fade does.
    property real progress: 0

    signal accepted(var item)
    signal submitted

    onExpandedChanged: root.progress = root.expanded ? 1 : 0
    onSuggestionsChanged: root.activeIndex = -1
    onValueChanged: {
        if (field.text !== root.value)
            field.text = root.value;
    }

    readonly property real fieldHeight: 56
    readonly property real optionMinHeight: 56
    readonly property real dividerHeight: 1
    readonly property color containerColor: BlurService.solidBackgroundColor(
                                                Appearance.m3colors.m3surfaceContainerHigh)
    readonly property color dividerColor: Appearance.colors.colOutlineVariant
    readonly property real windowHeight: root.Window.window ? root.Window.window.height : 900
    readonly property real maxSurfaceHeight: root.windowHeight * 2 / 3
    readonly property real resultsHeight: Math.min(root.suggestions.length * root.optionMinHeight, Math.max(0,
                                                                                                            root.maxSurfaceHeight
                                                                                                            - root.fieldHeight
                                                                                                            - root.dividerHeight))
    readonly property real surfaceHeight: root.expanded && root.suggestions.length > 0 ? root.fieldHeight
                                                                                         + root.dividerHeight
                                                                                         + root.resultsHeight :
                                                                                         root.fieldHeight
    readonly property bool showResults: root.expanded && root.suggestions.length > 0
    property int activeIndex: -1

    implicitWidth: 360
    implicitHeight: root.fieldHeight

    Behavior on progress {
        NumberAnimation {
            duration: Appearance.animation.expressiveFastEffects.duration
            easing.type: Appearance.animation.expressiveFastEffects.type
            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
        }
    }

    function containsSearchPoint(p) {
        return surface.contains(p);
    }
    function focusSearch() {
        field.forceActiveFocus();
        field.selectAll();
        root.expand();
    }
    function expand() {
        if (root.suggestions.length > 0 && !root.expanded)
            root.expanded = true;
    }

    function collapse() {
        if (!root.expanded && root.activeIndex === -1)
            return;
        root.expanded = false;
        root.activeIndex = -1;
    }

    function dismiss() {
        root.collapse();
        root.value = "";
        field.focus = false;
    }

    function clear() {
        root.collapse();
        field.text = "";
        root.value = "";
        root.activeIndex = -1;
        field.forceActiveFocus();
    }

    function choose(index) {
        const item = root.suggestions[index];
        if (!item)
            return;
        root.dismiss();
        root.accepted(item);
    }

    function moveActive(step) {
        const count = root.suggestions.length;
        if (count === 0)
            return;
        const current = root.activeIndex;
        const next = current < 0 ? (step > 0 ? 0 : count - 1) : (current + step + count) % count;
        root.activeIndex = next;
        optionList.positionViewAtIndex(next, ListView.Contain);
    }

    // Expanded surface. Its corners switch to 28dp on open (md-search-bar
    // toggles the docked-open class; it does not interpolate the radius).
    Rectangle {
        id: surface

        z: 10
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.surfaceHeight
        radius: root.expanded ? Appearance.rounding.extraLarge : root.fieldHeight / 2
        color: root.containerColor
        clip: true

        Behavior on height {
            NumberAnimation {
                duration: root.expanded ? Appearance.animation.expressiveFastSpatial.duration :
                                          Appearance.animation.expressiveFastEffects.duration
                easing.type: root.expanded ? Appearance.animation.expressiveFastSpatial.type :
                                             Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: root.expanded ? Appearance.animation.expressiveFastSpatial.bezierCurve :
                                                    Appearance.animation.expressiveFastEffects.bezierCurve
            }
        }

        RowLayout {
            id: fieldRow

            height: root.fieldHeight
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            // 48dp icon box, inset 4dp from the field edge.
            Item {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.leftMargin: 4

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "search"
                    iconSize: 24
                    fill: 1
                    color: Appearance.colors.colOnSurface
                }
            }

            TextField {
                id: field

                Layout.fillWidth: true
                Layout.preferredHeight: root.fieldHeight
                leftPadding: 4
                rightPadding: 4
                topPadding: 0
                bottomPadding: 0
                verticalAlignment: TextInput.AlignVCenter
                background: null
                placeholderText: root.placeholder
                placeholderTextColor: Appearance.colors.colOnSurfaceVariant
                color: Appearance.colors.colOnSurface
                selectionColor: Appearance.colors.colSecondaryContainer
                selectedTextColor: Appearance.colors.colOnSecondaryContainer
                font.family: Typography.bodyLarge.family
                font.pixelSize: Typography.bodyLarge.pixelSize
                font.weight: Typography.bodyLarge.weight
                selectByMouse: true
                activeFocusOnTab: true
                Accessible.name: placeholderText
                onTextEdited: {
                    root.value = text;
                    root.activeIndex = -1;
                    root.expanded = root.suggestions.length > 0;
                    optionList.positionViewAtBeginning();
                }
                onActiveFocusChanged: {
                    if (activeFocus)
                        root.expand();
                    else
                        root.collapse();
                }

                Keys.onPressed: event => {
                    if (field.inputMethodComposing)
                        return;
                    if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                        if (root.suggestions.length === 0)
                            return;
                        event.accepted = true;
                        if (!root.expanded) {
                            root.expand();
                            return;
                        }
                        root.moveActive(event.key === Qt.Key_Down ? 1 : -1);
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (root.expanded && root.activeIndex >= 0) {
                            event.accepted = true;
                            root.choose(root.activeIndex);
                        } else if (root.suggestions.length > 0 && field.text.trim().length > 0) {
                            event.accepted = true;
                            root.choose(0);
                        } else {
                            root.submitted();
                        }
                    } else if (event.key === Qt.Key_Escape) {
                        if (root.expanded) {
                            event.accepted = true;
                            root.collapse();
                        } else if (field.text.length > 0) {
                            event.accepted = true;
                            root.clear();
                        }
                    }
                }
            }

            // Trailing clear icon box: only present with a value.
            Item {
                Layout.preferredWidth: field.text.length > 0 ? 48 : 0
                Layout.preferredHeight: 48
                Layout.rightMargin: 4
                visible: field.text.length > 0

                RippleButton {
                    anchors.fill: parent
                    buttonRadius: Appearance.rounding.full
                    containerColor: "transparent"
                    stateLayerColor: Appearance.colors.colOnSurfaceVariant
                    Accessible.name: qsTr("Clear search")
                    onClicked: root.clear()

                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 24
                        fill: 1
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }
        }

        // Docked layout divider (SearchViewTokens.DividerColor = Outline).
        Rectangle {
            id: divider

            anchors.top: fieldRow.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.dividerHeight
            color: root.dividerColor
            visible: root.showResults
            opacity: root.progress
        }

        ListView {
            id: optionList

            anchors.top: divider.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.resultsHeight
            clip: true
            visible: root.showResults
            model: root.suggestions
            interactive: root.showResults
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: root.activeIndex
            opacity: root.progress

            delegate: Item {
                id: optionRow

                required property var modelData
                required property int index

                width: optionList.width
                height: root.optionMinHeight
                readonly property bool active: index === root.activeIndex

                // Focus/hover state layer (CommonRippleNode state layer).
                Rectangle {
                    anchors.fill: parent
                    color: Appearance.colors.colOnSurface
                    opacity: optionRow.active ? Appearance.interaction.focusStateLayerOpacity : (
                                                    optionHover.hovered
                                                    ? Appearance.interaction.hoverStateLayerOpacity : 0)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.animation.expressiveFastEffects.duration
                            easing.type: Appearance.animation.expressiveFastEffects.type
                            easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 24
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 16

                    MaterialSymbol {
                        Layout.alignment: Qt.AlignVCenter
                        visible: (optionRow.modelData.icon || "") !== ""
                        text: optionRow.modelData.icon || ""
                        iconSize: 24
                        fill: 1
                        color: Appearance.colors.colOnSurfaceVariant
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: optionRow.modelData.label || ""
                            color: Appearance.colors.colOnSurface
                            font.family: Typography.bodyLarge.family
                            font.pixelSize: Typography.bodyLarge.pixelSize
                            font.weight: Typography.bodyLarge.weight
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: (optionRow.modelData.supportingText || "") !== ""
                            text: optionRow.modelData.supportingText || ""
                            color: Appearance.colors.colOnSurfaceVariant
                            font.family: Typography.bodyMedium.family
                            font.pixelSize: Typography.bodyMedium.pixelSize
                            elide: Text.ElideRight
                        }
                    }
                }

                HoverHandler {
                    id: optionHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.choose(optionRow.index)
                }
            }
        }
    }
}

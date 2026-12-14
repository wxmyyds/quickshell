pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

ColumnLayout {
    id: root

    required property string title
    required property string zone
    required property var values
    required property var options
    property Item otherZone: null
    readonly property var available: {
        const used = root.otherZone ? root.values.concat(root.otherZone.values) : root.values;
        return root.options.filter(option => !used.includes(option.value));
    }
    property string draggedId: ""
    readonly property bool dragging: draggedId !== ""

    signal added(string componentId)
    signal removed(string componentId)
    signal moved(string componentId, string targetZone, int index)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    spacing: Metrics.spacingS
    z: dragging ? 1 : 0
    onVisibleChanged: {
        if (!visible) {
            root.draggedId = "";
            if (addPicker && addPicker.expanded)
                addPicker.closeMenu();
        }
    }

    function slotAt(point) {
        const local = grid.mapFromItem(null, point.x, point.y);
        const row = Math.max(0, Math.floor(local.y / (Appearance.list.oneLineHeight + grid.rowSpacing)));
        const column = grid.columns === 2 && local.x >= grid.width / 2 ? 1 : 0;
        return Math.min(values.length, row * grid.columns + column);
    }

    function drop(point) {
        const id = root.draggedId;
        root.draggedId = "";
        const other = root.otherZone;
        const target = other && other.contains(other.mapFromItem(null, point.x, point.y)) ? other : root;
        if (!target.contains(target.mapFromItem(null, point.x, point.y)))
            return;
        const index = target.slotAt(point);
        if (target !== root || Math.min(index, values.length - 1) !== values.indexOf(id))
            root.moved(id, target.zone, index);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Metrics.spacingS

        Text {
            Layout.fillWidth: true
            text: root.title
            color: Appearance.colors.colOnSurface
            font.family: Typography.titleSmall.family
            font.pixelSize: Typography.titleSmall.pixelSize
            font.weight: Typography.titleSmall.weight
            elide: Text.ElideRight
        }

        IconButton {
            id: addButton

            iconName: "add"
            variant: "tonal"
            enabled: root.available.length > 0
            accessibleName: qsTr("Add to %1").arg(root.title)
            onClicked: addPicker.toggleMenuAt(addButton.mapToItem(addPicker, 0, height))

            SearchSelectMenuField {
                id: addPicker

                width: 240
                height: 1
                visible: false
                options: root.available
                showCheckmark: false
                closeOnAccept: true
                onAccepted: value => root.added(value)
                leadingDelegate: Component {
                    MaterialSymbol {
                        property var optionData: null

                        anchors.centerIn: parent
                        text: optionData ? optionData.icon : ""
                        iconSize: Metrics.iconM
                        fill: 1
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.minimumHeight: Metrics.controlHeightM
        visible: root.values.length === 0
        text: qsTr("No components yet")
        color: Appearance.colors.colOnSurfaceVariant
        font.family: Typography.bodyMedium.family
        font.pixelSize: Typography.bodyMedium.pixelSize
        verticalAlignment: Text.AlignVCenter
    }

    Grid {
        id: grid

        Layout.fillWidth: true
        columns: width >= 400 ? 2 : 1
        rowSpacing: Metrics.spacingS
        columnSpacing: Metrics.spacingS

        Repeater {
            model: root.values

            delegate: SettingsRow {
                id: tile

                required property string modelData
                readonly property var option: root.options.find(entry => entry.value === tile.modelData)

                width: grid.columns === 2 ? (grid.width - grid.columnSpacing) / 2 : grid.width
                height: Appearance.list.oneLineHeight
                iconName: option ? option.icon : "widgets"
                title: option ? option.label : modelData
                highlighted: drag.active
                z: drag.active ? 1 : 0
                transform: Translate {
                    x: drag.active ? drag.activeTranslation.x : 0
                    y: drag.active ? drag.activeTranslation.y : 0
                }

                trailing: IconButton {
                    id: removeButton

                    iconName: "close"
                    iconSize: Metrics.iconS
                    controlSize: Metrics.controlHeightS
                    accessibleName: qsTr("Remove %1").arg(tile.title)
                    onClicked: root.removed(tile.modelData)
                }

                DragHandler {
                    id: drag

                    target: null
                    enabled: !removeButton.down && (root.otherZone !== null || root.values.length > 1)
                    property point lastPosition
                    onCentroidChanged: {
                        if (active)
                            lastPosition = centroid.scenePosition;
                    }
                    onActiveChanged: {
                        if (active) {
                            lastPosition = centroid.scenePosition;
                            root.draggedId = tile.modelData;
                        } else if (root.draggedId === tile.modelData) {
                            root.drop(lastPosition);
                        }
                    }
                    onCanceled: root.draggedId = ""
                }
            }
        }
    }
}

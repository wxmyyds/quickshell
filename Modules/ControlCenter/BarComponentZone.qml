pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common

Item {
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

    readonly property real tileHeight: Appearance.list.oneLineHeight
    readonly property real tileWidth: Math.max(0, (flow.width - flow.spacing) / 2)
    property string draggedId: ""
    property point dragPosition
    readonly property bool dragging: root.draggedId !== ""
    readonly property var draggedOption: root.dragging ? root.options.find(entry => entry.value
                                                                                    === root.draggedId) : null

    signal added(string componentId)
    signal removed(string componentId)
    signal moved(string componentId, string targetZone, int index)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    Layout.minimumWidth: 0
    implicitHeight: column.implicitHeight
    z: dragging ? 1 : 0

    onVisibleChanged: {
        if (!visible) {
            root.draggedId = "";
            if (addPicker && addPicker.expanded)
                addPicker.closeMenu();
        }
    }

    function slotAt(point) {
        const local = flow.mapFromItem(null, point.x, point.y);
        const row = Math.max(0, Math.floor(local.y / (root.tileHeight + flow.spacing)));
        return Math.min(root.values.length, row * 2 + (local.x >= flow.width / 2 ? 1 : 0));
    }

    function drop() {
        const id = root.draggedId;
        root.draggedId = "";
        if (!root.values.includes(id))
            return;
        const point = root.dragPosition;
        const other = root.otherZone;
        const target = other && other.contains(other.mapFromItem(null, point.x, point.y)) ? other : root;
        if (!target.contains(target.mapFromItem(null, point.x, point.y)))
            return;
        const index = target.slotAt(point);
        if (target !== root || Math.min(index, root.values.length - 1) !== root.values.indexOf(id))
            root.moved(id, target.zone, index);
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: Metrics.spacingS

        RowLayout {
            Layout.fillWidth: true
            spacing: Metrics.spacingS
            Text {
                Layout.fillWidth: true
                text: root.title
                color: Appearance.colors.colOnSurface
                font.family: Fonts.ui
                font.pixelSize: 15
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            IconButton {
                id: addButton
                iconName: "add"
                variant: "tonal"
                controlSize: 34
                iconSize: 20
                accessibleName: qsTr("Add to %1").arg(root.title)
                onClicked: addPicker.toggleMenuAt(addButton.mapToItem(addPicker, 0, height))
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.values.length === 0 ? 40 : flow.implicitHeight

            Text {
                visible: root.values.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("No components yet")
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Fonts.ui
                font.pixelSize: 13
            }

            Flow {
                id: flow
                width: parent.width
                spacing: Metrics.spacingS

                Repeater {
                    model: root.values

                    delegate: Rectangle {
                        id: tile

                        required property string modelData
                        readonly property var option: root.options.find(entry => entry.value
                                                                                 === tile.modelData)

                        readonly property bool isDragged: root.draggedId === tile.modelData
                        readonly property bool hovered: hoverHandler.hovered

                        width: root.tileWidth
                        height: root.tileHeight
                        radius: Appearance.rounding.small
                        color: hovered ? Appearance.colors.colLayer3Hover : Appearance.colors.colLayer3
                        opacity: isDragged ? 0.35 : 1

                        Behavior on color {
                            ColorAnimation {
                                duration: Appearance.animation.expressiveFastEffects.duration
                                easing.type: Appearance.animation.expressiveFastEffects.type
                                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                            }
                        }

                        HoverHandler {
                            id: hoverHandler
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 6
                            spacing: 8

                            MaterialSymbol {
                                Layout.alignment: Qt.AlignVCenter
                                text: tile.option ? tile.option.icon : "widgets"
                                iconSize: 20
                                fill: 1
                                color: Appearance.colors.colOnSurfaceVariant
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: tile.option ? tile.option.label : tile.modelData
                                color: Appearance.colors.colOnSurface
                                font.family: Fonts.ui
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            IconButton {
                                id: removeButton
                                iconName: "close"
                                iconSize: 16
                                controlSize: 28
                                accessibleName: qsTr("Remove %1").arg(tile.option ? tile.option.label :
                                                                                    tile.modelData)
                                onClicked: root.removed(tile.modelData)
                            }
                        }

                        DragHandler {
                            id: drag
                            target: null
                            enabled: !removeButton.down && (root.otherZone !== null || root.values.length > 1)
                            acceptedButtons: Qt.LeftButton
                            grabPermissions: PointerHandler.CanTakeOverFromAnything
                            onCentroidChanged: if (active)
                                                   root.dragPosition = centroid.scenePosition
                            onActiveChanged: {
                                if (active) {
                                    root.dragPosition = centroid.scenePosition;
                                    root.draggedId = tile.modelData;
                                } else if (root.draggedId === tile.modelData) {
                                    root.drop();
                                }
                            }
                            onCanceled: root.draggedId = ""
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: ghost
        visible: root.dragging
        readonly property point localPosition: root.mapFromItem(null, root.dragPosition.x,
                                                                root.dragPosition.y)

        x: localPosition.x - width / 2
        y: localPosition.y - height / 2
        width: root.tileWidth
        height: root.tileHeight
        radius: Appearance.rounding.small
        color: Appearance.colors.colLayer3Active
        opacity: 0.95
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: Metrics.spacingS
            MaterialSymbol {
                text: root.draggedOption ? root.draggedOption.icon : "widgets"
                iconSize: 20
                fill: 1
                color: Appearance.colors.colOnSurface
            }
            Text {
                Layout.fillWidth: true
                text: root.draggedOption ? root.draggedOption.label : root.draggedId
                color: Appearance.colors.colOnSurface
                font.family: Fonts.ui
                font.pixelSize: 13
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }
    }

    SearchSelectMenuField {
        id: addPicker
        width: 220
        height: 1
        visible: false
        options: root.available.length ? root.available : [
                                             {
                                                 value: "",
                                                 label: qsTr("All components added"),
                                                 enabled: false
                                             }
                                         ]
        showCheckmark: false
        closeOnAccept: true
        itemHeight: 40
        onAccepted: value => {
            if (root.available.some(entry => entry.value === value))
                root.added(value);
        }
        leadingDelegate: Component {
            MaterialSymbol {
                property var optionData: null
                anchors.centerIn: parent
                text: optionData?.icon || ""
                iconSize: 20
                fill: 1
                color: Appearance.colors.colOnSurfaceVariant
            }
        }
    }
}

import QtQuick

Item {
    id: root

    required property var model
    required property real rowHeight
    required property real padding
    required property real gap
    required property Component surface

    implicitHeight: padding * 2 + model.length * rowHeight + Math.max(0, model.length - 1) * gap

    Loader {
        anchors.fill: parent
        sourceComponent: root.surface
    }
}

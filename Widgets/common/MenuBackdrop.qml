import QtQuick

Item {
    id: root

    required property var model
    required property real rowHeight
    required property real padding
    required property real gap
    required property Component surface

    property real innerPadding: 0
    readonly property real sectionSpacing: gap + 2 * innerPadding
    property real scrollOffset: 0
    property real shadowExtent: 0

    readonly property var breaks: {
        const rows = [];
        for (let i = 1; i < model.length; ++i) {
            if (model[i].separatorBefore)
                rows.push(i);
        }
        return rows;
    }
    implicitHeight: padding * 2 + model.length * rowHeight + breaks.length * sectionSpacing

    function gapTop(i) {
        return padding + breaks[i] * rowHeight + i * sectionSpacing + innerPadding - scrollOffset;
    }

    function startsGroup(index) {
        return index === 0 || breaks.includes(index);
    }

    // Clip the surface and its shadow together. No layer may paint across a gap.
    Repeater {
        model: root.breaks.length + 1
        delegate: Item {
            required property int index
            readonly property bool first: index === 0
            readonly property bool last: index === root.breaks.length
            readonly property real start: first ? 0 : Math.max(0, root.gapTop(index - 1) + root.gap)
            readonly property real end: last ? root.height : Math.min(root.height, root.gapTop(index))
            x: -root.shadowExtent
            y: start - (first ? root.shadowExtent : 0)
            width: root.width + 2 * root.shadowExtent
            height: end - y + (last ? root.shadowExtent : 0)
            visible: end > start
            clip: !first || !last
            Loader {
                readonly property bool firstSection: parent.first
                readonly property bool lastSection: parent.last
                x: root.shadowExtent
                y: parent.start - parent.y
                width: root.width
                height: Math.max(0, parent.end - parent.start)
                sourceComponent: root.surface
            }
        }
    }
}

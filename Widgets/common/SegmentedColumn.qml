import QtQuick
import QtQuick.Layouts
import qs.Common

ColumnLayout {
    id: root

    property real itemSpacing: Appearance.rounding.seam

    signal segmentsChanged

    spacing: root.itemSpacing

    function collectRows(item, out) {
        if (!item)
            return;
        if (item.materialSegmentedItem === true) {
            if (item.modelSegmented)
                return;
            out.push(item.visible ? item : null);
            return;
        }
        if (item.segmentsVisible === false) {
            out.push(null);
            return;
        }
        const kids = item.children;
        if (!kids || kids.length === 0)
            return;
        for (let i = 0; i < kids.length; i += 1)
            collectRows(kids[i], out);
    }

    function collectAllRows(item, out) {
        if (!item)
            return;
        if (item.materialSegmentedItem === true) {
            out.push(item);
            return;
        }
        const kids = item.children;
        if (!kids || kids.length === 0)
            return;
        for (let i = 0; i < kids.length; i += 1)
            collectAllRows(kids[i], out);
    }

    function refreshSegments() {
        const rows = [];
        for (let i = 0; i < children.length; i += 1)
            collectRows(children[i], rows);
        const assigned = [];
        let run = [];
        const flush = function () {
            const count = run.length;
            for (let i = 0; i < count; i += 1) {
                run[i].segmentedIndex = i;
                run[i].segmentedCount = count;
                assigned.push(run[i]);
            }
            run = [];
        };
        for (let i = 0; i < rows.length; i += 1) {
            if (rows[i] === null)
                flush();
            else
                run.push(rows[i]);
        }
        flush();
        const all = [];
        for (let i = 0; i < children.length; i += 1)
            collectAllRows(children[i], all);
        for (let i = 0; i < all.length; i += 1) {
            if (assigned.indexOf(all[i]) === -1) {
                all[i].segmentedIndex = -1;
                all[i].segmentedCount = -1;
            }
        }
    }

    function notify() {
        root.segmentsChanged();
        root.refreshSegments();
    }

    onChildrenChanged: Qt.callLater(root.refreshSegments)
    Component.onCompleted: Qt.callLater(root.refreshSegments)
}

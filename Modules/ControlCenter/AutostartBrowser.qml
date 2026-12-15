pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Widgets.common
import qs.Services

ColumnLayout {
    id: root
    signal selected(var application)
    property bool keyboardSelection: false
    readonly property var candidates: {
        const existing = new Set(AutostartService.entries.map(entry => entry.fileName));
        return (ApplicationService.applications || []).filter(app => {
            const id = AutostartService.desktopId(app);
            return id && !existing.has(id);
        });
    }
    spacing: Metrics.spacingM
    SettingsSearchBar {
        id: search
        Layout.fillWidth: true
        placeholder: qsTr("Search applications")
        Component.onCompleted: focusSearch()
        onValueChanged: {
            root.keyboardSelection = false;
            list.currentIndex = 0;
            list.positionViewAtBeginning();
        }
        Keys.onDownPressed: {
            if (root.keyboardSelection)
                list.incrementCurrentIndex();
            else
                list.currentIndex = 0;
            root.keyboardSelection = true;
        }
        Keys.onUpPressed: {
            if (root.keyboardSelection)
                list.decrementCurrentIndex();
            else
                list.currentIndex = list.count - 1;
            root.keyboardSelection = true;
        }
        onSubmitted: if (list.currentItem && !AutostartService.busy)
                         root.selected(list.currentItem.modelData)
    }
    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: Appearance.list.gap
        model: {
            const query = search.value.trim().toLocaleLowerCase();
            const all = root.candidates;
            return !query ? all : all.filter(app => [app.name, app.id, app.genericName, app.comment, ...(app.keywords
                                                                                                         || [])].some(
                v => String(v || "").toLocaleLowerCase().includes(query)));
        }
        delegate: SettingsRow {
            id: entry
            required property var modelData
            required property int index
            width: list.width
            segmentIndex: index
            segmentCount: list.count
            title: modelData.name || modelData.id
            supportingText: modelData.genericName || modelData.comment || modelData.id
            highlighted: root.keyboardSelection && ListView.isCurrentItem
            enabled: !AutostartService.busy
            leading: ThemeIcon {
                anchors.centerIn: parent
                width: Metrics.iconM
                height: width
                iconSource: ApplicationService.iconSource(entry.modelData.icon)
            }
            trailing: MaterialSymbol {
                text: "add"
                iconSize: Metrics.iconM
                color: Appearance.colors.colPrimary
            }
            interactive: true
            onClicked: root.selected(modelData)
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: qsTr("No matching applications")
            color: Appearance.colors.colOnSurfaceVariant
        }
    }
}

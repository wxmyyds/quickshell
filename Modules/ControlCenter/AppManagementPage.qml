pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Clavis.Runtime
import qs.Common
import qs.Components
import qs.Widgets.common
import "../../Common/functions/PackageBrowser.js" as Browser

Item {
    id: root
    property string sortBy: "name"
    property var selected: null
    readonly property string subpageTitle: selected?.name || selected?.packageName || ""
    readonly property Item searchLeaf: selected ? detail : list
    readonly property var ordered: Browser.sorted(catalog.packages, sortBy)
    function goBack() {
        if (!selected)
            return false;
        selected = null;
        return true;
    }
    function openSearchPath() {
        goBack();
        return "ready";
    }
    InstalledPackages {
        id: catalog
        Component.onCompleted: refresh()
    }
    ColumnLayout {
        anchors.fill: parent
        visible: !root.selected
        spacing: Metrics.spacingM
        RowLayout {
            Layout.fillWidth: true
            SettingsInlineField {
                id: search
                Layout.fillWidth: true
                horizontalAlignment: TextInput.AlignLeft
                placeholderText: qsTr("Search apps and packages")
                Accessible.name: placeholderText
                leftPadding: Metrics.spacingL
                background: Rectangle {
                    radius: height / 2
                    color: Appearance.colors.colSurfaceContainerHigh
                    border.width: search.activeFocus ? 2 : 0
                    border.color: Appearance.colors.colPrimary
                }
            }
            ActionButton {
                text: qsTr("Refresh")
                iconName: "refresh"
                enabled: !catalog.loading
                onClicked: catalog.refresh()
            }
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                id: include
                text: qsTr("Show dependencies")
                checkable: true
                checked: true
                filled: checked
                iconName: checked ? "check" : "filter_list"
            }
            Item {
                Layout.fillWidth: true
            }
            SplitMenuButton {
                leadingIcon: "sort"
                currentValue: root.sortBy
                model: [
                    {
                        value: "name",
                        label: qsTr("App name")
                    },
                    {
                        value: "time",
                        label: qsTr("Install time")
                    },
                    {
                        value: "package",
                        label: qsTr("Package name")
                    }
                ]
                onValueSelected: value => root.sortBy = value
            }
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: message.length > 0
            tone: catalog.error ? "error" : "info"
            message: catalog.loading ? qsTr("Reading installed packages…") : catalog.error || (list.count
                                                                                               ? "" : qsTr(
                                                                                                     "No matching packages"))
        }
        StyledListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            reuseItems: true
            spacing: Appearance.list.gap
            animateAppearance: false
            model: Browser.filter(root.ordered, include.checked, search.text)
            onModelChanged: positionViewAtBeginning()
            delegate: SettingsLink {
                id: row
                required property var modelData
                required property int index
                width: list.width
                segmentIndex: index
                segmentCount: list.count
                title: modelData.name || modelData.packageName
                supportingText: modelData.name ? modelData.packageName : modelData.version
                stateText: root.sortBy === "time" ? root.formatTime(modelData.installedAt) : modelData.name
                                                    ? modelData.version : ""
                leading: Item {
                    Image {
                        id: image
                        anchors.fill: parent
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                        source: !row.modelData.icon ? "" : row.modelData.icon.startsWith("/") ? "file://"
                                                                                                + row.modelData.icon :
                                                                                                Quickshell.iconPath(
                                                                                                    row.modelData.icon,
                                                                                                    true)
                    }
                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: image.status !== Image.Ready
                        text: "package_2"
                        iconSize: Metrics.iconM
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
                enabled: !catalog.loading
                onClicked: root.selected = catalog.details(modelData.packageName)
            }
        }
    }
    function formatTime(seconds) {
        return seconds > 0 ? new Date(seconds * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat) : qsTr(
                                 "Unknown");
    }
    Loader {
        id: detail
        anchors.fill: parent
        active: !!root.selected
        sourceComponent: PackageDetailsPage {
            catalogSource: catalog
            info: root.selected
            installed: root.formatTime(root.selected?.installedAt)
        }
    }
}

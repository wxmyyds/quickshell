pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Widgets.common
import "../../Common/functions/PackageBrowser.js" as Browser

SettingsListPage {
    id: root
    required property var catalogSource
    required property var info
    required property string installed
    property var tree: info ? Browser.children(info.dependencies, [info.packageName]) : []
    SettingsListGroup {
        SettingsValue {
            title: root.info?.packageName || ""
            iconName: "package_2"
            value: root.info?.description || ""
        }
        SettingsValue {
            title: qsTr("Version")
            value: root.info?.version || ""
        }
        SettingsValue {
            title: qsTr("Installed")
            value: root.installed
        }
        SettingsValue {
            title: qsTr("Install reason")
            value: root.info?.isDependency ? qsTr("Dependency") : qsTr("Explicitly installed")
        }
    }
    SettingsListGroup {
        title: qsTr("Dependency tree")
        SettingsValue {
            visible: !root.tree.length
            title: qsTr("None")
        }
        Repeater {
            model: root.tree
            delegate: SettingsRow {
                id: node
                required property int index
                required property var modelData
                readonly property var dependencies: !modelData.packageName || modelData.cycle ? [] :
                                                                                                root.catalogSource.details(
                                                                                                    modelData.packageName).dependencies
                Layout.fillWidth: true
                Layout.leftMargin: Math.min(8, modelData.path.length - 1) * Metrics.spacingL
                title: modelData.requirement
                iconName: modelData.cycle ? "sync" : !modelData.packageName ? "warning" : !interactive
                                                                              ? "package_2" : modelData.open
                                                                                ? "expand_less" :
                                                                                  "expand_more"
                supportingText: modelData.cycle ? qsTr("Circular dependency") : !modelData.packageName ? qsTr(
                                                                                                             "Not satisfied") :
                                                                                                         modelData.requirement
                                                                                                         !== modelData.packageName
                                                                                                         ? modelData.packageName :
                                                                                                           ""
                interactive: dependencies.length > 0
                activeFocusOnTab: interactive
                Accessible.name: title
                Accessible.role: interactive ? Accessible.Button : Accessible.StaticText
                Accessible.onPressAction: if (interactive)
                                              clicked()
                Keys.onReturnPressed: if (interactive)
                                          clicked()
                Keys.onSpacePressed: if (interactive)
                                         clicked()
                onClicked: root.tree = Browser.toggle(root.tree, index, dependencies)
            }
        }
    }
    SettingsListGroup {
        SettingsValue {
            title: qsTr("Required by")
            value: root.info?.requiredBy.join(", ") || qsTr("None")
        }
        SettingsValue {
            title: qsTr("Declared conflicts")
            value: root.info?.conflicts.join(", ") || qsTr("None")
        }
    }
}

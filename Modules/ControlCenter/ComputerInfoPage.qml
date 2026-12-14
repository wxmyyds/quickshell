pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

StyledFlickable {
    id: root
    property bool presentationActive: false
    onPresentationActiveChanged: SystemIdentityService.setUptimeConsumer("computer-info", presentationActive)
    Component.onCompleted: SystemIdentityService.initialize()
    Component.onDestruction: SystemIdentityService.setUptimeConsumer("computer-info", false)
    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + Metrics.pageMargin * 2
    ColumnLayout {
        id: column
        width: Math.min(640, Math.max(0, root.width - Metrics.pageMargin * 2))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Metrics.pageMargin
        spacing: Metrics.spacingL
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: message.length > 0
            message: SystemIdentityService.errorMessage
            tone: "error"
        }
        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("Device")
            contentSpacing: Appearance.list.gap
            Repeater {
                model: [
                    {
                        title: qsTr("Model"),
                        key: "productName"
                    },
                    {
                        title: qsTr("Computer"),
                        key: "chassis"
                    },
                    {
                        title: qsTr("Operating system"),
                        key: "distroName"
                    },
                    {
                        title: qsTr("Host name"),
                        key: "hostName"
                    },
                    {
                        title: qsTr("Kernel"),
                        key: "kernelRelease"
                    },
                    {
                        title: qsTr("Architecture"),
                        key: "architecture"
                    },
                    {
                        title: qsTr("Compositor"),
                        key: "wmName"
                    },
                    {
                        title: qsTr("Uptime"),
                        key: "uptimeText"
                    }
                ]
                delegate: SettingsRow {
                    id: row
                    required property var modelData
                    Layout.fillWidth: true
                    title: modelData.title
                    trailing: Text {
                        Layout.maximumWidth: row.width * 0.6
                        text: SystemIdentityService.ready ? SystemIdentityService[row.modelData.key] || "—" :
                                                            "—"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Fonts.ui
                        font.pixelSize: Typography.bodyMedium.pixelSize
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                }
            }
        }
        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("Software")
            contentSpacing: Appearance.list.gap
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Clavis version")
                supportingText: SystemIdentityService.clavisVersion || "—"
            }
            SettingsRow {
                Layout.fillWidth: true
                enabled: false
                opacity: 0.38
                title: qsTr("Check for updates")
                supportingText: qsTr("Currently unavailable")
            }
        }
    }
}

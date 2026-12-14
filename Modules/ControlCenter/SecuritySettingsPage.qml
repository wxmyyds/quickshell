pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

StyledFlickable {
    id: root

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
            tone: IdleService.lastError ? "error" : "info"
            message: IdleService.lastError || (!IdleService.policyEnabled ? qsTr(
                                                                                "Idle management is off. Automatic locking is inactive.") :
                                                                            "")
        }
        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("Lock screen")
            contentSpacing: Appearance.list.gap
            SettingsSearchAnchor {
                target: lockRow
                declaration:
                    '{"id":"security.lock","route":"security","title":"Screen lock","context":"SecuritySettingsPage","icon":"lock","aliases":["idle","lock timeout"]}'
            }
            SettingsRow {
                Layout.fillWidth: true
                title: qsTr("Lock screen style")
                trailing: SearchSelectMenuField {
                    Layout.preferredWidth: 180
                    options: PersonalizationConfig.lockScreenStyles
                    value: PersonalizationConfig.lockScreenStyle
                    closeOnAccept: true
                    Accessible.name: qsTr("Lock screen style")
                    onAccepted: value => PersonalizationConfig.setLockScreenStyle(value)
                }
            }
            SettingsRow {
                id: lockRow
                Layout.fillWidth: true
                title: qsTr("Screen lock")
                enabled: IdleService.policyReady
                trailing: StyledSwitch {
                    checked: IdleService.lockEnabled
                    Accessible.name: lockRow.title
                    onToggled: IdleService.configureStage("lock", checked, IdleService.lockTimeout,
                                                          IdleService.lockRespectInhibitors)
                }
            }
            SettingsRow {
                Layout.fillWidth: true
                visible: IdleService.lockEnabled
                enabled: IdleService.policyReady
                title: qsTr("Lock timeout (seconds)")
                supportingText: qsTr("Set to 0 to disable the timer.")
                trailing: MaterialTextField {
                    id: duration
                    Layout.preferredWidth: 124
                    compact: true
                    inputMethodHints: Qt.ImhDigitsOnly
                    maximumLength: 5
                    Accessible.name: qsTr("Lock timeout (seconds)")
                    validator: RegularExpressionValidator {
                        regularExpression: /[0-9]{1,5}/
                    }
                    error: !acceptableInput || Number(text) > 86400
                    text: String(IdleService.lockTimeout)
                    onAccepted: focus = false
                    onActiveFocusChanged: {
                        if (activeFocus)
                            return;
                        if (enabled && visible && !error && Number(text) !== IdleService.lockTimeout)
                            IdleService.configureStage("lock", IdleService.lockEnabled, Number(text),
                                                       IdleService.lockRespectInhibitors);
                        text = Qt.binding(() => String(IdleService.lockTimeout));
                    }
                }
            }
            SettingsRow {
                Layout.fillWidth: true
                visible: IdleService.lockEnabled
                enabled: IdleService.policyReady
                title: qsTr("Skip while keeping awake")
                trailing: StyledSwitch {
                    checked: IdleService.lockRespectInhibitors
                    Accessible.name: qsTr("Skip while keeping awake")
                    onToggled: IdleService.configureStage("lock", IdleService.lockEnabled,
                                                          IdleService.lockTimeout, checked)
                }
            }
        }
        SettingsSection {
            Layout.fillWidth: true
            title: qsTr("Security")
            contentSpacing: Appearance.list.gap
            Repeater {
                model: [qsTr("Change password"), qsTr("Fingerprint")]
                delegate: SettingsRow {
                    required property string modelData
                    Layout.fillWidth: true
                    enabled: false
                    opacity: 0.38
                    title: modelData
                    supportingText: qsTr("Currently unavailable")
                }
            }
        }
    }
}

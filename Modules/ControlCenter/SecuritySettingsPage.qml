pragma ComponentBehavior: Bound

import QtQuick
import qs.Widgets.common
import qs.Services

Item {
    id: root
    property bool lockOpen: false
    readonly property bool lockTimerEnabled: IdleService.policyEnabled && IdleService.lockEnabled
                                             && IdleService.lockTimeout > 0
    readonly property bool lockInhibited: IdleService.inhibited && IdleService.lockRespectInhibitors
    readonly property string subpageTitle: lockOpen ? qsTr("Lock screen") : ""
    readonly property Item searchLeaf: lockOpen ? details.searchLeaf : overview.searchLeaf
    function goBack() {
        if (!lockOpen)
            return false;
        lockOpen = false;
        return true;
    }
    function openSearchPath(path, serial) {
        const target = ControlCenterService.searchTarget;
        lockOpen = target?.anchor === true && target.id !== "security.password";
        return "ready";
    }
    SettingsListPage {
        id: overview
        anchors.fill: parent
        hubPage: true
        active: !root.lockOpen
        banner: InlineStatusBanner {
            visible: message.length > 0
            tone: "error"
            message: PasswordChangeService.error
        }
        SettingsListGroup {
            SettingsLink {
                title: qsTr("Lock screen")
                iconName: "lock"
                stateText: !IdleService.policyReady ? "" : root.lockTimerEnabled && !root.lockInhibited
                                                      ? qsTranslate("SettingsCategoryPage", "On") :
                                                        qsTranslate("SettingsCategoryPage", "Off")
                onClicked: root.lockOpen = true
            }
            SettingsLink {
                id: password
                title: qsTr("Change password")
                iconName: "password"
                supportingText: qsTr("Change your login and lock screen password in the terminal.")
                expandSupportingText: true
                enabled: !PasswordChangeService.busy
                onClicked: PasswordChangeService.open()
                SettingsSearchAnchor {
                    target: password
                    declaration:
                        '{"id":"security.password","route":"security","title":"Change password","context":"SecuritySettingsPage","icon":"password","aliases":["login password","lock screen password"]}'
                }
            }
            SettingsToggle {
                title: qsTr("Fingerprint")
                enabled: false
                supportingText: qsTr("Currently unavailable")
            }
        }
    }
    SettingsListPage {
        id: details
        anchors.fill: parent
        active: root.lockOpen
        banner: InlineStatusBanner {
            visible: message.length > 0
            message: {
                if (IdleService.lastError || !IdleService.policyReady)
                    return IdleService.lastError;
                if (!IdleService.policyEnabled)
                    return qsTr("Idle management is off. Automatic locking is inactive.");
                if (root.lockTimerEnabled && root.lockInhibited)
                    return qsTr("Keep awake is preventing automatic locking.");
                return "";
            }
            tone: IdleService.lastError ? "error" : "info"
        }
        SettingsListGroup {
            title: qsTranslate("IdleContent", "Idle management")
            SettingsToggle {
                id: keepAwake
                iconName: "coffee"
                title: qsTranslate("IdleContent", "Keep awake")
                enabled: IdleService.policyReady && !IdleService.busy
                checked: IdleService.inhibited
                onToggled: value => IdleService.setInhibited(value)
            }
            SettingsToggle {
                id: automaticIdle
                iconName: "schedule"
                title: qsTranslate("IdleContent", "Automatic idle")
                enabled: IdleService.policyReady
                checked: IdleService.policyEnabled
                onToggled: value => IdleService.setPolicyEnabled(value)
            }
        }
        IdleStageSettings {
            id: dimGroup
            stageName: "dim"
            stageTitle: qsTranslate("IdleContent", "Dim screen")
            stageIcon: "brightness_4"
        }
        IdleStageSettings {
            id: lockGroup
            stageName: "lock"
            stageTitle: qsTranslate("IdleContent", "Lock session")
            stageIcon: "lock"
        }
        IdleStageSettings {
            id: displayOffGroup
            stageName: "displayOff"
            stageTitle: qsTranslate("IdleContent", "Turn off displays")
            stageIcon: "display_settings"
        }
        IdleStageSettings {
            id: suspendGroup
            stageName: "suspend"
            stageTitle: qsTranslate("IdleContent", "Suspend system")
            stageIcon: "mode_standby"
        }
        SettingsSearchAnchor {
            target: keepAwake
            declaration:
                '{"id":"security.keep-awake","route":"security","title":"Keep awake","context":"IdleContent","icon":"coffee","aliases":["inhibit"]}'
        }
        SettingsSearchAnchor {
            target: automaticIdle
            declaration:
                '{"id":"security.automatic-idle","route":"security","title":"Idle management","context":"IdleContent","icon":"schedule","aliases":["Automatic idle"]}'
        }
        SettingsSearchAnchor {
            target: dimGroup
            declaration:
                '{"id":"security.dim","route":"security","title":"Dim screen","context":"IdleContent","icon":"brightness_4","aliases":["Dim percentage","dim timeout"]}'
        }
        SettingsSearchAnchor {
            target: lockGroup
            declaration:
                '{"id":"security.lock","route":"security","title":"Screen lock","context":"SecuritySettingsPage","icon":"lock","aliases":["idle","lock timeout","Lock session"]}'
        }
        SettingsSearchAnchor {
            target: displayOffGroup
            declaration:
                '{"id":"security.display-off","route":"security","title":"Turn off displays","context":"IdleContent","icon":"display_settings","aliases":["display timeout"]}'
        }
        SettingsSearchAnchor {
            target: suspendGroup
            declaration:
                '{"id":"security.suspend","route":"security","title":"Suspend system","context":"IdleContent","icon":"mode_standby","aliases":["sleep","suspend timeout"]}'
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Rectangle {
    id: itemRoot
    required property Item panel
    required property var wifiNetwork
    property int segmentIndex: -1
    property int segmentCount: -1
    readonly property bool networkAskingPassword: !!wifiNetwork && !!itemRoot.panel.passwordTarget
                                                  && itemRoot.panel.passwordTarget.uuid === wifiNetwork.uuid
                                                  && NetworkService.passwordRequestSsid === wifiNetwork.ssid
                                                  && NetworkService.passwordRequestDeviceName
                                                  === wifiNetwork.deviceName
    readonly property bool primaryWifi: !!wifiNetwork?.active && !NetworkService.wiredConnected
    property real promptProgress: networkAskingPassword ? 1 : 0
    readonly property real promptHeight: (passwordContent.implicitHeight + Appearance.spacing.medium)
                                         * promptProgress
    Behavior on promptProgress {
        enabled: itemRoot.panel.foreground && itemRoot.visible
        NumberAnimation {
            duration: Appearance.animation.elementResize.duration
            easing.type: Appearance.animation.elementResize.type
            easing.bezierCurve: Appearance.animation.elementResize.bezierCurve
        }
    }

    function submitPassword() {
        const password = passwordField.text;
        if (!itemRoot.networkAskingPassword || !itemRoot.panel.canChange || !passwordField.valid)
            return;
        NetworkService.changePassword(wifiNetwork, password);
    }

    implicitHeight: row.implicitHeight + promptHeight
    height: implicitHeight
    radius: 0
    clip: true
    color: "transparent"
    onNetworkAskingPasswordChanged: {
        if (!networkAskingPassword) {
            passwordField.text = "";
            passwordField.fieldItem.focus = false;
            passwordField.passwordVisible = false;
        }
    }

    WifiDeviceRow {
        id: row
        network: itemRoot.wifiNetwork
        segmentIndex: itemRoot.segmentIndex
        segmentCount: itemRoot.segmentCount
        enabled: !!network && itemRoot.panel.canChange
        interactive: enabled && !busy && !itemRoot.networkAskingPassword
        onClicked: {
            if (connected) {
                ControlCenterService.openSearch("general.network.section.connection-information");
                return;
            }
            itemRoot.panel.cancelPassword();
            itemRoot.panel.passwordTarget = network;
            if (saved)
                NetworkService.connectProfile(network);
            else
                NetworkService.connectToWifiNetwork(network);
        }

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }

        trailing: RowLayout {
            spacing: Appearance.spacing.xSmall

            MaterialSymbol {
                visible: itemRoot.primaryWifi && itemRoot.panel.connectionLimited &&
                         !NetworkService.captivePortal
                text: "report"
                iconSize: Appearance.list.trailingIconSize
                color: Appearance.colors.colOnSurfaceVariant
            }
            IconButton {
                visible: itemRoot.primaryWifi && NetworkService.captivePortal
                iconName: "captive_portal"
                accessibleName: qsTranslate("NetworkPage", "Sign-in required")
                onClicked: itemRoot.panel.openPortal()
            }
            IconButton {
                visible: row.saved || row.connected || !!row.network?.known
                controlSize: 36
                enabled: !itemRoot.networkAskingPassword
                iconName: "more_vert"
                iconSize: 19
                iconColor: Appearance.colors.colOnLayer2
                accessibleName: qsTranslate("NetworkContent", "Network action")
                hoverStateLayerColor: Appearance.colors.colLayer3Hover
                pressedStateLayerColor: Appearance.colors.colLayer3Active
                onClicked: networkMenu.open()

                StyledMenu {
                    id: networkMenu

                    StyledMenuItem {
                        included: row.connected
                        enabled: itemRoot.panel.canChange && row.connected
                        iconName: "link_off"
                        text: qsTranslate("NetworkContent", "Disconnect")
                        onTriggered: NetworkService.disconnectNetwork(itemRoot.wifiNetwork)
                    }

                    StyledMenuItem {
                        included: row.saved || !!row.network?.known
                        enabled: itemRoot.panel.canChange
                        iconName: "delete"
                        destructive: true
                        text: qsTranslate("NetworkContent", "Forget network")
                        onTriggered: {
                            itemRoot.panel.requestForget(itemRoot.wifiNetwork);
                        }
                    }
                }
            }
        }
    }

    Item {
        enabled: itemRoot.networkAskingPassword
        height: itemRoot.promptHeight
        opacity: itemRoot.promptProgress
        visible: opacity > 0
        clip: true

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            topMargin: row.implicitHeight
        }

        ColumnLayout {
            id: passwordContent

            spacing: Metrics.spacingL

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: Appearance.spacing.medium
                rightMargin: Appearance.spacing.medium
                topMargin: Appearance.spacing.small
            }

            OutlinedTextField {
                id: passwordField
                readonly property bool valid: (text.length >= 8 && text.length <= 63) ||
                                              /^[0-9A-Fa-f]{64}$/.test(text)
                Layout.fillWidth: true
                labelText: qsTranslate("NetworkContent", "Network password")
                passwordToggle: true
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                enabled: itemRoot.panel.canChange
                errorText: text.length && !valid ? qsTranslate("AddNetworkPage",
                                                               "Password must be 8–63 characters or a 64-digit hexadecimal PSK") :
                                                   ""
                onAccepted: itemRoot.submitPassword()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Metrics.spacingL

                Item {
                    Layout.fillWidth: true
                }

                ActionButton {
                    text: qsTranslate("NetworkContent", "Cancel")
                    onClicked: itemRoot.panel.cancelPassword()
                }

                ActionButton {
                    text: qsTranslate("NetworkContent", "Connect")
                    enabled: itemRoot.panel.canChange && passwordField.valid
                    filled: true
                    onClicked: itemRoot.submitPassword()
                }
            }
        }
    }
}

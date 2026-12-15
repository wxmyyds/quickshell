pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets.common

// Shared in-page navigation for Wi-Fi and Ethernet. The editor stays loaded
// behind a password challenge so retrying does not discard unsaved changes.
Item {
    id: root

    property string currentPage: ""
    property string profileParentPage: ""
    property var selectedProfile: null
    property var connectionTarget: null
    property var passwordTarget: null
    property string joinError: ""
    property bool joining: false
    property int joinSerial: 0
    readonly property bool wifiDetailsOpen: currentPage === "profile" && selectedProfile?.type === "wifi"
    readonly property Item information: wifiDetailsOpen ? detail.item?.information ?? null : null
    readonly property string subpageTitle: {
        if (root.passwordTarget)
            return qsTr("Connect to “%1”").arg(root.passwordTarget.ssid);
        switch (root.currentPage) {
        case "saved":
            return qsTr("All saved networks");
        case "add":
            return qsTr("Add network");
        case "profile":
            if (root.wifiDetailsOpen)
                return root.selectedProfile.ssid || root.selectedProfile.name;
            return qsTr("Connection settings: %1").arg(root.selectedProfile?.ssid || root.selectedProfile
                                                       ?.name || "");
        default:
            return "";
        }
    }
    readonly property Item searchLeaf: root.passwordTarget ? challenge.searchLeaf : root.currentPage
                                                             === "saved" ? saved.searchLeaf : detail.item
                                                                           ?.searchLeaf ?? null
    readonly property bool opened: !!root.subpageTitle
    enabled: opened

    function openSavedNetworks() {
        WifiProfiles.refresh();
        root.currentPage = "saved";
        saved.contentY = 0;
    }

    function openNearby(network) {
        if (!network.known && network.isSecure && !NetworkService.supportsWifiPassword(network)) {
            root.connectNetwork(network);
            return;
        }
        root.joinError = "";
        nearbySettings.load({});
        root.passwordTarget = network;
        challenge.contentY = 0;
        if (network.isSecure)
            password.fieldItem.forceActiveFocus();
    }

    function openProfile(profile) {
        if (!profile)
            return;
        root.profileParentPage = root.currentPage;
        detail.sourceComponent = null;
        root.selectedProfile = profile;
        if (profile.type === "wifi")
            WifiProfiles.refresh();
        detail.sourceComponent = profile.type === "wifi" ? wifiEditor : editor;
        root.currentPage = "profile";
    }

    function openAddNetwork() {
        detail.sourceComponent = null;
        detail.sourceComponent = add;
        root.currentPage = "add";
    }

    function goBack() {
        if (root.passwordTarget) {
            root.clearPassword();
            return true;
        }
        if (!root.currentPage)
            return false;
        root.currentPage = root.currentPage === "profile" ? root.profileParentPage : "";
        root.profileParentPage = "";
        return true;
    }

    function dismiss() {
        root.clearPassword();
        root.connectionTarget = null;
        root.currentPage = "";
        root.selectedProfile = null;
        root.profileParentPage = "";
    }

    function clearPassword() {
        root.connectionTarget = null;
        ++root.joinSerial;
        root.joining = false;
        root.joinError = "";
        if (root.passwordTarget && NetworkService.passwordRequestSsid === root.passwordTarget.ssid)
            NetworkService.cancelPasswordRequest(root.passwordTarget);
        password.text = "";
        password.passwordVisible = false;
        root.passwordTarget = null;
    }

    function showRequestedPassword() {
        const target = root.connectionTarget;
        if (!target || target.type === "wired" || NetworkService.passwordRequestSsid !== target.ssid
                || NetworkService.passwordRequestDeviceName !== target.deviceName)
            return;
        if (!root.passwordTarget)
            root.openNearby(target);
        root.connectionTarget = null;
    }

    function connectNetwork(network) {
        root.connectionTarget = network;
        if (network.nativeSettings)
            NetworkService.connectProfile(network);
        else
            NetworkService.connectNetwork(network, null);
        if (!NetworkService.busy)
            root.showRequestedPassword();
    }

    function submitPassword() {
        const network = root.passwordTarget;
        if (!network || !password.valid || !nearbySettings.valid || NetworkService.busy || root.joining)
            return;
        root.joinError = "";
        root.joining = true;
        const secret = password.text;
        password.text = "";
        password.passwordVisible = false;
        if (!network.known && nearbySettings.dirty) {
            const serial = ++root.joinSerial;
            NetworkService.joinWifi(network, secret, nearbySettings.changes, (success, result, message) => {
                if (serial !== root.joinSerial)
                    return;
                root.joining = false;
                if (success)
                    root.clearPassword();
                else
                    root.joinError = message;
            });
            return;
        }
        root.connectionTarget = network;
        if (network.isSecure)
            NetworkService.changePassword(network, secret);
        else
            NetworkService.connectNetwork(network, null);
    }

    Component.onDestruction: root.clearPassword()
    Connections {
        target: NetworkService
        function onOperationSucceeded(operation) {
            if (operation === "connect" && root.connectionTarget) {
                root.connectionTarget = null;
                if (root.joining)
                    root.clearPassword();
            }
        }
        function onOperationFailed(operation, message) {
            if (operation === "connect" && root.connectionTarget) {
                root.joining = false;
                root.showRequestedPassword();
                root.connectionTarget = null;
            }
        }
    }

    SavedNetworksPage {
        id: saved
        anchors.fill: parent
        active: root.currentPage === "saved" && !root.passwordTarget
        populated: root.currentPage === "saved" || root.profileParentPage === "saved" || opacity > 0
        onDetailRequested: profile => root.openProfile(profile)
    }
    PageTransitionLayer {
        id: detailLayer
        anchors.fill: parent
        active: !root.passwordTarget && (root.currentPage === "profile" || root.currentPage === "add")
        Loader {
            id: detail
            anchors.fill: parent
            active: root.currentPage === "profile" || root.currentPage === "add" || detailLayer.opacity > 0
            onActiveChanged: if (!active) {
                                 sourceComponent = null;
                                 root.selectedProfile = null;
                             }
        }
    }
    Component {
        id: wifiEditor
        WifiDetailPage {
            target: root.selectedProfile
            onRemoved: if (root.wifiDetailsOpen)
                           root.goBack()
        }
    }
    Component {
        id: editor
        NetworkProfileEditor {
            target: root.selectedProfile
            onConnectRequested: profile => root.connectNetwork(profile)
            onProfileForgotten: if (root.currentPage === "profile") {
                                    root.clearPassword();
                                    root.goBack();
                                }
        }
    }
    Component {
        id: add
        AddNetworkPage {
            onCompleted: root.goBack()
        }
    }
    SettingsListPage {
        id: challenge
        anchors.fill: parent
        active: !!root.passwordTarget
        banner: InlineStatusBanner {
            visible: message.length > 0
            tone: "error"
            message: root.joinError || NetworkService.lastError
        }
        SettingsFormField {
            id: password
            visible: !!root.passwordTarget?.isSecure
            enabled: !root.joining
            readonly property bool valid: !root.passwordTarget?.isSecure || (text.length >= 8 && text.length
                                                                             <= 63) ||
                                          /^[0-9A-Fa-f]{64}$/.test(text)
            Layout.fillWidth: true
            labelText: qsTranslate("NetworkPage", "Password")
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            passwordToggle: true
            errorText: text.length && !valid ? qsTranslate("AddNetworkPage",
                                                           "Password must be 8–63 characters or a 64-digit hexadecimal PSK") :
                                               ""
            onAccepted: root.submitPassword()
        }
        WifiAdvancedGroup {
            id: nearbySettings
            visible: !root.passwordTarget?.known
            enabled: !root.joining
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            InlineBusyIndicator {
                busy: root.joining
            }
            ActionButton {
                text: qsTranslate("NetworkPage", "Cancel")
                onClicked: root.clearPassword()
            }
            ActionButton {
                text: qsTranslate("NetworkPage", "Connect")
                filled: true
                enabled: password.valid && nearbySettings.valid && !NetworkService.busy && !root.joining
                onClicked: root.submitPassword()
            }
        }
    }
}

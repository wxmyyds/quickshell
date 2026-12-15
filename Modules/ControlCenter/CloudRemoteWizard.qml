pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

FloatingWindow {
    id: root

    property var parentModal: null
    property string wizardState: "providerSelection"
    property int currentPage: 0
    property var selectedProvider: null
    property string remoteName: ""
    property string searchText: ""
    property bool showAdvancedOptions: false
    property var currentOption: null
    property string currentStateToken: ""
    property string questionAnswer: ""
    property string questionError: ""
    property bool oauthLikely: false
    property bool autoSelectDefault: false
    property bool wizardCreatedRemote: false
    property var acceptedAnswers: ({})

    readonly property var filteredProviders: {
        const query = root.searchText.trim().toLowerCase();
        return RcloneService.providers.filter(provider => {
            if (!provider || provider.Hide === true)
                return false;
            if (query === "")
                return true;
            return String(provider.Name || "").toLowerCase().indexOf(query) >= 0 || String(
                        provider.Description || "").toLowerCase().indexOf(query) >= 0;
        });
    }
    readonly property bool processing: root.wizardState === "processing" || root.wizardState === "cancelling"

    function showWindow() {
        if (!root.parentModal || RcloneService.configBusy)
            return;
        root.resetWizard();
        root.visible = true;
        if (RcloneService.providers.length === 0)
            RcloneService.loadProviders();
        Qt.callLater(() => providerSearch.forceActiveFocus());
    }

    function resetWizard() {
        root.wizardState = RcloneService.providers.length > 0 ? "providerSelection" : "providersLoading";
        root.currentPage = 0;
        root.selectedProvider = null;
        root.remoteName = "";
        root.searchText = "";
        root.showAdvancedOptions = false;
        root.clearQuestion();
        root.oauthLikely = false;
        root.autoSelectDefault = RcloneService.writableRemotes().length === 0;
        root.wizardCreatedRemote = false;
        root.acceptedAnswers = {};
    }

    function clearQuestion() {
        root.currentOption = null;
        root.currentStateToken = "";
        root.questionAnswer = "";
        root.questionError = "";
    }

    function dismiss() {
        root.questionAnswer = "";
        root.acceptedAnswers = {};
        if (root.wizardCreatedRemote && RcloneService.configRemoteName === root.remoteName
                && RcloneService.configBusy && (RcloneService.configState === "processing"
                                                || RcloneService.configState === "question")) {
            root.wizardState = "cancelling";
            RcloneService.cancelRemoteConfiguration();
            return;
        }
        root.finishWizard();
    }

    function chooseProvider(provider) {
        remoteNameField.errorText = "";
        root.selectedProvider = provider;
        root.remoteName = "";
        root.wizardState = "remoteName";
        root.currentPage = 1;
        Qt.callLater(() => remoteNameField.fieldItem.forceActiveFocus());
    }

    function remoteNameError() {
        const value = RcloneService.normalizeRemoteName(root.remoteName).trim();
        if (value === "")
            return qsTr("Name cannot be empty");
        if (!RcloneService.validRemoteName(value))
            return qsTr("Names cannot contain a colon or path separator");
        if (RcloneService.remoteByName(value))
            return qsTr("Cloud storage with this name already exists");
        return "";
    }

    function beginConfiguration() {
        const error = root.remoteNameError();
        if (error !== "") {
            remoteNameField.errorText = error;
            return;
        }
        remoteNameField.errorText = "";
        root.remoteName = RcloneService.normalizeRemoteName(root.remoteName).trim();
        root.wizardState = "processing";
        root.currentPage = 2;
        root.wizardCreatedRemote = RcloneService.startRemoteConfiguration(root.remoteName, String(
                                                                              root.selectedProvider.Name
                                                                              || ""));
        if (!root.wizardCreatedRemote) {
            root.wizardState = "error";
            root.questionError = qsTr("Could not start cloud storage setup");
        }
    }

    function defaultAnswer(option) {
        if (!option)
            return "";
        if (option.DefaultStr !== undefined && option.DefaultStr !== null)
            return String(option.DefaultStr);
        if (option.Default === undefined || option.Default === null)
            return "";
        if (typeof option.Default === "boolean")
            return option.Default ? "true" : "false";
        return String(option.Default);
    }

    function receiveQuestion() {
        const question = RcloneService.configQuestion;
        if (!root.visible || !root.wizardCreatedRemote || RcloneService.configRemoteName !== root.remoteName
                || !question || !question.option)
            return;
        const option = question.option;
        const defaultValue = root.defaultAnswer(option);
        if (!question.error && String(option.Name || "") === "config_fs_advanced") {
            if (RcloneService.answerConfigQuestion(question.state, root.showAdvancedOptions ? "true" :
                                                                                              "false"))
                return;
        } else if (!question.error && option.Advanced === true && !root.showAdvancedOptions && (defaultValue
                                                                                                !== "" || option.Required
                                                                                                !== true)) {
            if (RcloneService.answerConfigQuestion(question.state, defaultValue))
                return;
        }
        answerField.passwordVisible = false;
        questionPage.contentY = 0;
        root.currentOption = option;
        root.currentStateToken = String(question.state || "");
        root.questionAnswer = defaultValue;
        root.questionError = String(question.error || "");
        root.wizardState = "question";
        root.currentPage = 2;
        root.oauthLikely = false;
    }

    function isNumericType(type) {
        return ["int", "int8", "int16", "int32", "int64", "uint", "uint8", "uint16", "uint32", "uint64",
                "float", "float32", "float64"].indexOf(String(type || "").toLowerCase()) >= 0;
    }

    function answerError() {
        if (!root.currentOption)
            return qsTr("The configuration question is unavailable");
        const answer = String(root.questionAnswer || "");
        if (root.currentOption.Required === true && answer.trim() === "")
            return qsTr("This field is required");
        if (root.isNumericType(root.currentOption.Type) && answer.trim() !== "" && !isFinite(Number(answer)))
            return qsTr("Enter a valid number");
        return "";
    }

    function submitAnswer() {
        const error = root.answerError();
        if (error !== "") {
            root.questionError = error;
            return;
        }
        const optionName = String(root.currentOption.Name || "");
        const answer = String(root.questionAnswer || "");
        if (!RcloneService.answerConfigQuestion(root.currentStateToken, answer)) {
            root.questionError = qsTr("Could not submit the configuration answer");
            return;
        }
        if (root.currentOption.IsPassword !== true && root.currentOption.Sensitive !== true) {
            const answers = Object.assign({}, root.acceptedAnswers);
            answers[optionName] = answer;
            root.acceptedAnswers = answers;
        }
        root.oauthLikely = optionName === "config_is_local" && answer === "true";
        root.questionAnswer = "";
        root.questionError = "";
        root.wizardState = "processing";
        root.currentStateToken = "";
        root.currentOption = null;
    }

    function finishWizard() {
        root.wizardCreatedRemote = false;
        root.visible = false;
        root.clearQuestion();
        root.acceptedAnswers = {};
    }

    visible: false
    parentWindow: root.parentModal
    // Stable compositor rule identity; visible headings remain localized.
    title: "clavis-control-center-cloud-add"
    implicitWidth: 720
    implicitHeight: 680
    minimumSize: Qt.size(560, 520)
    color: "transparent"
    onClosed: root.dismiss()

    Connections {
        target: RcloneService

        function onProvidersLoaded() {
            if (root.visible && root.currentPage === 0)
                root.wizardState = "providerSelection";
        }

        function onProvidersLoadFailed(message) {
            if (root.visible && root.currentPage === 0) {
                root.wizardState = "error";
                root.questionError = message;
            }
        }

        function onConfigQuestionReady() {
            if (root.visible)
                Qt.callLater(root.receiveQuestion);
        }

        function onConfigSucceeded(remoteName, remoteType) {
            if (!root.visible || !root.wizardCreatedRemote || remoteName !== root.remoteName)
                return;
            root.wizardCreatedRemote = false;
            root.wizardState = "success";
            root.currentPage = 3;
            root.clearQuestion();
        }

        function onConfigFailed(message) {
            if (root.visible && root.wizardCreatedRemote) {
                root.wizardCreatedRemote = false;
                root.wizardState = "error";
                root.currentPage = 2;
                root.questionError = message;
                root.questionAnswer = "";
            }
        }

        function onConfigCancelled() {
            if (root.visible && root.wizardState === "cancelling")
                root.finishWizard();
        }

        function onRemotesRevisionChanged() {
            if (root.visible && root.wizardState === "success" && root.autoSelectDefault && RcloneService.remoteByName(
                        root.remoteName)) {
                RcloneService.setDefaultRemote(root.remoteName);
                root.autoSelectDefault = false;
            }
        }
    }

    FilledCardSurface {
        id: windowBackground

        anchors.fill: parent
    }

    CompositorBlurRegion {
        targetWindow: root
        backgroundItem: windowBackground
        radius: windowBackground.radius
    }

    FocusScope {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: event => {
            root.dismiss();
            event.accepted = true;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Metrics.spacingL
            spacing: Metrics.spacingM
            WizardHeader {
                Layout.fillWidth: true
                title: root.currentPage < 2 ? qsTr("Add cloud storage") : root.currentPage === 3 ? qsTr(
                                                                                                       "Cloud storage connected") :
                                                                                                   root.wizardState
                                                                                                   === "error"
                                                                                                   ? qsTr("Setup failed") :
                                                                                                     qsTr("Setting up")
                subtitle: root.currentPage === 0 ? qsTr("Choose a service") : root.currentPage === 1
                                                   && root.selectedProvider
                                                   ? RcloneService.providerDisplayName(String(
                                                                                           root.selectedProvider.Name
                                                                                           || "")) : root.currentPage
                                                     === 2 ? root.remoteName : ""
                showBack: root.currentPage === 1
                closeEnabled: root.wizardState !== "cancelling"
                onBackRequested: {
                    root.currentPage = 0;
                    root.wizardState = "providerSelection";
                }
                onCloseRequested: root.dismiss()
            }
            InlineStatusBanner {
                Layout.fillWidth: true
                visible: message !== ""
                tone: "error"
                message: root.currentPage === 0 ? root.questionError || RcloneService.providersError :
                                                  root.currentPage === 2 && root.wizardState === "error"
                                                  ? root.questionError : ""
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                PageTransitionLayer {
                    anchors.fill: parent
                    hubPage: true
                    active: root.currentPage === 0
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: Metrics.spacingM
                        SettingsFormField {
                            id: providerSearch

                            Layout.fillWidth: true
                            labelText: qsTr("Search cloud storage services")
                            text: root.searchText
                            onTextChanged: root.searchText = text
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: Appearance.list.gap
                            model: root.filteredProviders
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: SettingsLink {
                                id: providerRow
                                required property int index
                                required property var modelData
                                width: ListView.view.width
                                segmentIndex: index
                                segmentCount: root.filteredProviders.length
                                title: RcloneService.providerDisplayName(String(modelData.Name || ""))
                                onClicked: root.chooseProvider(modelData)
                                leading: Component {
                                    CloudProviderIcon {
                                        remoteType: String(providerRow.modelData.Name || "")
                                        iconSize: Metrics.iconM
                                    }
                                }
                            }
                            InlineBusyIndicator {
                                anchors.centerIn: parent
                                busy: RcloneService.providersLoading
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !RcloneService.providersLoading && !RcloneService.providersError &&
                                         !root.filteredProviders.length
                                text: qsTr("No matching services")
                                color: Appearance.colors.colOnSurfaceVariant
                                font.family: Fonts.ui
                                font.pixelSize: Typography.bodyMedium.pixelSize
                            }
                        }
                    }
                }
                SettingsListPage {
                    anchors.fill: parent
                    active: root.currentPage === 1
                    SettingsFormField {
                        id: remoteNameField

                        Layout.fillWidth: true
                        labelText: qsTr("Name")
                        text: root.remoteName
                        supportingText: qsTr("Used to identify this cloud storage in Clavis and rclone.")
                        onTextChanged: {
                            root.remoteName = text;
                            errorText = "";
                        }
                        onAccepted: root.beginConfiguration()
                    }
                    SettingsListGroup {
                        SettingsToggle {
                            title: qsTr("Show advanced options")
                            iconName: "tune"
                            checked: root.showAdvancedOptions
                            onToggled: value => root.showAdvancedOptions = value
                        }
                    }
                }
                SettingsListPage {
                    id: questionPage
                    readonly property var examples: (Array.isArray(root.currentOption?.Examples)
                                                     ? root.currentOption.Examples : []).map(example => ({
                                                         label: String(example.Help || example.Value || ""),
                                                         value: String(example.Value ?? "")
                                                     }))
                    readonly property bool exclusive: examples.length > 0 && root.currentOption?.Exclusive
                                                      === true

                    readonly property bool booleanOption: String(root.currentOption?.Type || "").toLowerCase(
                                                              ) === "bool"
                    readonly property string optionName: String(root.currentOption?.Name || qsTr("Value"))
                    anchors.fill: parent
                    active: root.currentPage === 2 && root.wizardState === "question"
                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: String(root.currentOption?.Help || "")
                        textFormat: Text.PlainText
                        color: Appearance.colors.colOnSurfaceVariant
                        font.family: Typography.bodyMedium.family
                        font.pixelSize: Typography.bodyMedium.pixelSize
                        wrapMode: Text.Wrap
                    }
                    InlineStatusBanner {
                        Layout.fillWidth: true
                        visible: root.questionError !== "" && !answerField.visible
                        tone: "error"
                        message: root.questionError
                    }
                    SettingsListGroup {
                        SettingsChoice {
                            visible: questionPage.exclusive
                            title: questionPage.optionName
                            options: questionPage.examples
                            value: root.questionAnswer
                            placeholder: qsTr("Choose an option")
                            onAccepted: value => root.questionAnswer = value
                        }
                        SettingsToggle {
                            visible: !questionPage.exclusive && questionPage.booleanOption
                            title: questionPage.optionName
                            checked: root.questionAnswer === "true"
                            onToggled: value => root.questionAnswer = value ? "true" : "false"
                        }
                    }
                    SettingsFormField {
                        id: answerField
                        Layout.fillWidth: true
                        visible: !!root.currentOption && !questionPage.exclusive &&
                                 !questionPage.booleanOption
                        labelText: questionPage.optionName
                        text: root.questionAnswer
                        passwordToggle: root.currentOption ? root.currentOption.IsPassword === true
                                                             || root.currentOption.Sensitive === true : false
                        inputMethodHints: (root.currentOption && root.isNumericType(root.currentOption.Type)
                                           ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone) | (passwordToggle
                                                                                         ? Qt.ImhSensitiveData
                                                                                           | Qt.ImhNoPredictiveText :
                                                                                           Qt.ImhNone)
                        supportingText: root.currentOption && Array.isArray(root.currentOption.Examples)
                                        && root.currentOption.Examples.length > 0 ? qsTr(
                                                                                        "You can also enter a custom value") :
                                                                                    ""
                        errorText: root.questionError
                        onTextChanged: {
                            root.questionAnswer = text;
                            if (root.questionError !== String(RcloneService.configQuestion
                                                              && RcloneService.configQuestion.error || ""))
                                root.questionError = "";
                        }
                        onAccepted: root.submitAnswer()
                    }
                    SettingsListGroup {
                        visible: questionPage.examples.length > 0 && !questionPage.exclusive
                        SettingsChoice {
                            title: qsTr("Use a suggested value")
                            options: questionPage.examples
                            value: root.questionAnswer
                            placeholder: qsTr("Choose an option")
                            onAccepted: value => root.questionAnswer = value
                        }
                    }
                }
                SettingsListPage {
                    anchors.fill: parent
                    active: root.currentPage === 3 || (root.currentPage === 2 && root.wizardState
                                                       !== "question")

                    SettingsListGroup {
                        SettingsRow {
                            Layout.fillWidth: true
                            visible: root.processing
                            title: root.wizardState === "cancelling" ? qsTr("Cancelling setup…") :
                                                                       root.oauthLikely ? qsTr(
                                                                                              "Completing authorization") :
                                                                                          qsTr("Applying configuration…")
                            trailing: InlineBusyIndicator {
                                busy: root.processing
                            }
                        }
                        SettingsRow {
                            Layout.fillWidth: true
                            visible: root.currentPage === 3
                            iconName: "cloud_done"
                            title: root.remoteName
                            supportingText: root.selectedProvider ? RcloneService.providerDisplayName(String(
                                                                                                          root.selectedProvider.Name
                                                                                                          || "")) : ""
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: root.processing && root.oauthLikely && root.wizardState !== "cancelling"
                        text: qsTr(
                                  "If a browser opened, complete sign-in and authorization there. Clavis will continue automatically afterward.")
                        color: Appearance.colors.colOnSurfaceVariant
                        font.family: Typography.bodyMedium.family
                        font.pixelSize: Typography.bodyMedium.pixelSize
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: root.currentPage > 0
                Item {
                    Layout.fillWidth: true
                }
                ActionButton {
                    visible: root.currentPage < 3 && root.wizardState !== "error" && root.wizardState
                             !== "cancelling"
                    text: qsTr("Cancel")
                    onClicked: root.dismiss()
                }
                ActionButton {
                    visible: root.currentPage === 1 || root.wizardState === "question"
                    text: qsTr("Continue")
                    filled: true
                    onClicked: root.currentPage === 1 ? root.beginConfiguration() : root.submitAnswer()
                }
                ActionButton {
                    visible: root.currentPage === 3 && !root.autoSelectDefault
                             && RcloneService.selectedRemoteName !== root.remoteName
                    enabled: !RcloneService.isReadOnly(RcloneService.remoteByName(root.remoteName))
                    text: qsTr("Set as default cloud storage")
                    onClicked: {
                        if (RcloneService.setDefaultRemote(root.remoteName))
                            root.finishWizard();
                    }
                }
                ActionButton {
                    visible: root.currentPage === 3 || root.wizardState === "error"
                    text: qsTr("Done")
                    filled: true
                    onClicked: root.finishWizard()
                }
            }
        }
    }
}

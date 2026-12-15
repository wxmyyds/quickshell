pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import qs.Common
import "../../Common/NiriActionNames.js" as ActionNames
import Clavis.Keyboard
import qs.Services
import qs.Widgets.common

Item {
    id: root
    property var parentModal: null
    property bool presentationActive: false
    property var groups: []
    property var draft: null
    property string draftGroup: ""
    property string draftRevision: ""
    property var patch: ({})
    property var unset: []
    property bool advanced: false
    property bool recording: false
    property bool inlineRecording: false
    property bool editorOpen: false
    property string query: ""
    property string category: "all"
    clip: true
    readonly property Item searchLeaf: results
    readonly property bool bindsReady: NiriConfigService.ready("binds")
    readonly property bool canChange: bindsReady && !NiriConfigService.busy
    readonly property bool revisionMatches: !draft || draftRevision === NiriConfigService.revision
    readonly property var bindingsById: {
        // Diagnostics stay live even while the draft pins the displayed groups.
        const byId = Object.create(null);
        for (const binding of NiriConfigService.bindings)
            byId[binding.id] = binding;
        return byId;
    }
    property var visibleGroups: []
    property string displayedRevision: ""
    property var displayedCatalog: null
    property var displayedBindings: null
    readonly property string language: Qt.uiLanguage
    property string displayedLanguage: ""
    onLanguageChanged: Qt.callLater(rebuild)
    onGroupsChanged: updateVisibleGroups()
    onQueryChanged: updateVisibleGroups()
    onCategoryChanged: updateVisibleGroups()
    onDraftGroupChanged: updateVisibleGroups()

    function updateVisibleGroups() {
        if (category === "all" && !query) {
            visibleGroups = groups;
            return;
        }
        const filtered = groups.filter(group => group.id === draftGroup || (matchesCategory(group)
                                                                            && group.searchText.includes(
                                                                                query)));
        // A selected chip normally already belongs to the filtered result.
        if (filtered.length !== visibleGroups.length || filtered.some((group, i) => group
                                                                                    !== visibleGroups[i]))
            visibleGroups = filtered;
    }

    function matchesCategory(group) {
        switch (category) {
        case "assigned":
            return group.chips.length > 0;
        case "managed":
            return group.managedChips.length > 0;
        case "unassigned":
            return group.chips.length === 0;
        default:
            return true;
        }
    }

    function rebuild() {
        if (draft)
            return;
        // File contents are versioned separately from catalog support and translated names.
        const revision = NiriConfigService.revision;
        const catalog = NiriConfigService.actionCatalog;
        const bindings = NiriConfigService.bindings;
        if (revision === displayedRevision && (revision || bindings === displayedBindings) && catalog
                === displayedCatalog && language === displayedLanguage)
            return;
        displayedRevision = revision;
        displayedBindings = bindings;
        displayedCatalog = catalog;
        displayedLanguage = language;
        const result = [];
        const byAction = Object.create(null);
        catalog.forEach(entry => {
            const identity = entry.expression + ";";
            const group = {
                id: entry.id,
                identity: identity,
                name: ActionNames.translated(entry.name),
                expression: entry.expression,
                supported: entry.supported,
                error: entry.error || "",
                parameters: entry.parameters,
                builtin: true,
                chips: []
            };
            result.push(group);
            byAction[identity] = group;
        });
        bindings.forEach(binding => {
            let group = byAction[binding.group];
            if (!group) {
                group = {
                    id: binding.group,
                    identity: binding.group,
                    name: ActionNames.commandName(binding.action) || binding.action,
                    expression: binding.action,
                    supported: true,
                    builtin: false,
                    chips: []
                };
                byAction[binding.group] = group;
                result.push(group);
            }
            group.chips.push(binding);
        });
        result.forEach(group => {
            const titled = group.chips.find(chip => typeof chip.props["hotkey-overlay-title"] === "string"
                                                    && chip.props["hotkey-overlay-title"] !== "");
            if (titled)
                group.name = titled.props["hotkey-overlay-title"];
            group.searchText = (group.name + " " + group.expression).toLowerCase();
            // Right-to-left Flow displays the last chip first. Resolve titles before reversing.
            group.chips.reverse();
            group.managedChips = group.chips.filter(chip => chip.managed);
        });
        groups = result;
    }

    function edit(group, binding, expand = true) {
        if (editorOpen && draftGroup === group.id && draft && binding && draft.id === binding.id) {
            cancel();
            return;
        }
        recording = false;
        inlineRecording = false;
        editorOpen = expand;
        draftGroup = group.id;
        draftRevision = displayedRevision;
        patch = {};
        unset = [];
        advanced = false;
        draft = binding && !binding.draft ? Object.assign({}, binding) : {
                                                key: "",
                                                action: group.expression,
                                                props: {},
                                                parameters: group.parameters || false,
                                                managed: true,
                                                editable: true
                                            };
    }

    function addShortcut(group) {
        edit(group, null, false);
        inlineRecording = true;
        root.forceActiveFocus();
        recording = true;
    }

    function stopRecording() {
        recording = false;
        if (inlineRecording)
            cancel();
    }

    function addAction() {
        edit({
                 id: "draft",
                 expression: "",
                 parameters: false
             }, null);
    }
    function cancel(discardError = true) {
        if (discardError)
            NiriConfigService.clearEditError();
        recording = false;
        inlineRecording = false;
        editorOpen = false;
        if (dialog.visible)
            dialog.close();
        draft = null;
        draftGroup = "";
        rebuild();
    }
    onEditorOpenChanged: if (editorOpen)
                             Qt.callLater(openEditor)
    function openEditor() {
        if (editorOpen && draft)
            dialog.open();
    }
    Timer {
        interval: 1500
        running: root.recording && !inhibitor.active
        onTriggered: {
            root.stopRecording();
            NiriConfigService.error = qsTr("Shortcut recording is unavailable");
        }
    }
    ShortcutRecorder {
        id: inlineRecorder
        target: root
        enabled: root.inlineRecording && root.recording && inhibitor.active
        keymap: NiriConfigService.snapshot.keymap || ({})
        onCaptured: key => {
            root.recording = false;
            root.draft = Object.assign({}, root.draft, {
                                           key: key
                                       });
            if (root.draft.parameters || !root.draft.action) {
                root.inlineRecording = false;
                root.editorOpen = true;
            } else {
                NiriConfigService.save({
                                           operation: "save",
                                           id: "",
                                           revision: root.draftRevision,
                                           key: key,
                                           action: root.draft.action,
                                           patch: {},
                                           unset: []
                                       });
            }
        }
        onCancelled: root.stopRecording()
        onFailed: reason => {
            root.recording = false;
            root.inlineRecording = false;
            root.editorOpen = true;
            NiriConfigService.error = reason;
        }
    }
    function change(name, value) {
        patch = Object.assign({}, patch, {
                                  [name]: value
                              });
        unset = unset.filter(option => option !== name);
    }

    function option(name, fallback) {
        if (unset.indexOf(name) >= 0)
            return fallback;
        if (patch[name] !== undefined)
            return patch[name];
        return draft && draft.props[name] !== undefined ? draft.props[name] : fallback;
    }

    function currentBinding(binding) {
        return bindingsById[binding.id] || binding;
    }

    function bindingWarning(binding) {
        binding = root.currentBinding(binding);
        if (binding.collision)
            return qsTr("Shortcut conflicts");
        if (binding.invalid)
            return qsTr("Configuration validation failed");
        if (!binding.editable)
            return qsTr("This binding is read-only");
        return "";
    }

    function closeChildWindows() {
        cancel(false);
    }
    onPresentationActiveChanged: if (!presentationActive)
                                     cancel(false)
    // The shared service loads once and watches the configuration files thereafter.
    Component.onCompleted: rebuild()
    Component.onDestruction: recording = false

    Connections {
        target: NiriConfigService
        function onBindingsChanged() {
            Qt.callLater(root.rebuild);
        }
        function onActionCatalogChanged() {
            Qt.callLater(root.rebuild);
        }
        function onSaved() {
            if (root.draft && NiriConfigService.activeFeature === "binds")
                root.cancel();
        }
    }

    ShortcutInhibitor {
        id: inhibitor
        window: root.parentModal
        enabled: root.recording && root.presentationActive
        onCancelled: root.stopRecording()
        onActiveChanged: if (!active && root.recording)
                             root.stopRecording()
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: Metrics.spacingM

        NiriSetupPrompt {
            Layout.fillWidth: true
            title: qsTr("Keyboard shortcuts")
            description: qsTr(
                             "Create or connect the shortcuts file. Your existing bindings stay in their original files.")
            integrationState: NiriConfigService.state("binds")
            busy: NiriConfigService.busy && NiriConfigService.activeFeature === "binds"
            blocked: NiriConfigService.busy
            error: NiriConfigService.error
            onSetupRequested: NiriConfigService.setup("binds")
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: !!NiriConfigService.diagnostics.conflicts
            tone: "error"
            message: qsTr("Shortcut conflicts")
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: NiriConfigService.configurationMessage !== ""
            tone: "error"
            message: NiriConfigService.configurationMessage
        }
        InlineStatusBanner {
            Layout.fillWidth: true
            visible: root.bindsReady && NiriConfigService.error !== ""
            tone: "error"
            message: NiriConfigService.errorFeature === "binds" ? NiriConfigService.operationMessage :
                                                                  NiriConfigService.error
        }
        RowLayout {
            Layout.fillWidth: true
            SettingsSearchBar {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholder: qsTr("Search actions")
                onValueChanged: root.query = value.toLowerCase()
            }
            ActionButton {
                text: qsTr("Add action")
                iconName: "add"
                enabled: root.canChange
                onClicked: root.addAction()
            }
        }

        StyledButtonGroup {
            Layout.fillWidth: true
            currentValue: root.category
            enabled: !NiriConfigService.busy
            model: [
                {
                    value: "all",
                    label: qsTr("All")
                },
                {
                    value: "assigned",
                    label: qsTr("Assigned")
                },
                {
                    value: "managed",
                    label: qsTr("Assigned by me")
                },
                {
                    value: "unassigned",
                    label: qsTr("Unassigned")
                }
            ]
            onValueSelected: value => {
                if (root.category === value)
                    return;
                root.cancel();
                root.category = value;
            }
        }
        ActionButton {
            visible: root.inlineRecording
            text: qsTr("Cancel recording")
            onClicked: root.stopRecording()
        }
        StyledListView {
            id: results
            Layout.fillHeight: true
            Layout.fillWidth: true
            spacing: Appearance.list.gap
            reuseItems: true
            cacheBuffer: 3 * Appearance.list.twoLineHeight
            animateAppearance: false
            // Keep delegates and the viewport in place when a save only changes chip data.
            model: root.visibleGroups.length
            delegate: SettingsRow {
                id: row
                required property int index
                // A pooled delegate can briefly outlive its index when filtering.
                readonly property var group: root.visibleGroups[index] ?? null
                width: results.width
                segmentIndex: index
                segmentCount: results.count
                title: group?.name ?? ""
                supportingText: group?.error || group?.expression || ""
                trailing: RowLayout {
                    spacing: Metrics.spacingXS
                    Flow {
                        id: chips
                        Layout.preferredWidth: row.width * 0.43
                        Layout.maximumWidth: row.width * 0.43
                        spacing: Metrics.spacingXS
                        layoutDirection: Qt.RightToLeft
                        Loader {
                            id: recordingChip
                            active: root.inlineRecording && root.draftGroup === row.group?.id
                            visible: active
                            sourceComponent: ShortcutChip {
                                text: qsTr("Press shortcut...")
                                recordingStyle: true
                                width: Math.min(implicitWidth, chips.width)
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.recording
                                    acceptedButtons: Qt.AllButtons
                                    onClicked: mouse => inlineRecorder.captureMouse(mouse.button,
                                                                                    mouse.modifiers)
                                }
                            }
                        }
                        Repeater {
                            model: root.category === "managed" ? row.group?.managedChips ?? [] : row.group
                                                                 ?.chips ?? []
                            delegate: ShortcutChip {
                                required property var modelData
                                text: modelData.key
                                removable: !!modelData.id && modelData.managed
                                removalEnabled: root.bindsReady && root.revisionMatches
                                removalLabel: modelData.override ? qsTr("Remove override") : qsTr("Delete")
                                onRemoveRequested: {
                                    root.recording = false;
                                    NiriConfigService.save({
                                                               operation: "delete",
                                                               id: modelData.id,
                                                               revision: root.draft ? root.draftRevision :
                                                                                      root.displayedRevision
                                                           });
                                }
                                width: Math.min(implicitWidth, chips.width)
                                enabled: !NiriConfigService.busy
                                conflicting: !!root.currentBinding(modelData).collision
                                onClicked: root.edit(row.group, modelData)
                            }
                        }
                        Text {
                            visible: row.group?.chips.length === 0 && !recordingChip.active
                            width: Math.min(implicitWidth, chips.width)
                            text: row.group?.supported ? qsTr("Not configured") : qsTr(
                                                             "Unavailable in this niri version")
                            color: Appearance.colors.colSubtext
                            font.pixelSize: Typography.bodyMedium.pixelSize
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignRight
                            height: Math.max(implicitHeight, Metrics.controlHeightS)
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    Loader {
                        active: !!row.group && !row.group.builtin && row.group.managedChips.length > 0
                        visible: active
                        sourceComponent: IconButton {
                            iconName: "delete"
                            iconColor: Appearance.colors.colError
                            controlSize: Metrics.controlHeightS
                            iconSize: Metrics.iconS
                            enabled: !root.draft && root.canChange
                            accessibleName: qsTr("Delete action")
                            onClicked: NiriConfigService.save({
                                                                  operation: "delete-group",
                                                                  group: row.group.identity,
                                                                  revision: root.displayedRevision
                                                              })
                        }
                    }
                    IconButton {
                        iconName: "add_circle"
                        controlSize: Metrics.controlHeightS
                        iconSize: Metrics.iconS
                        enabled: !!row.group?.supported && root.canChange
                        accessibleName: qsTr("Add shortcut")
                        onClicked: root.addShortcut(row.group)
                    }
                }
            }
            Text {
                width: results.width
                visible: results.count === 0
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No matching actions")
                color: Appearance.colors.colOnSurfaceVariant
            }
        }
    }
    MaterialDialog {
        id: dialog
        anchors.centerIn: Overlay.overlay
        width: Math.min(560, root.width)
        dialogTitle: root.draftGroup === "draft" ? qsTr("Add action") : qsTr("Keyboard shortcuts")
        onClosed: if (root.editorOpen)
                      root.cancel()
        contentComponent: root.editorOpen && root.draft ? editor : null
    }
    Component {
        id: editor
        StyledFlickable {
            implicitHeight: Math.min(editorContent.implicitHeight, Math.max(160, root.height - 120))
            contentWidth: width
            contentHeight: editorContent.implicitHeight
            ColumnLayout {
                id: editorContent
                width: parent.width
                readonly property var bindingDraft: root.draft || ({
                                                                       key: "",
                                                                       action: "",
                                                                       props: {}
                                                                   })
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: !!message
                    tone: "error"
                    message: NiriConfigService.error
                }
                spacing: Metrics.spacingS
                enabled: !NiriConfigService.busy
                InlineStatusBanner {
                    Layout.fillWidth: true
                    message: root.bindingWarning(editorContent.bindingDraft)
                    visible: !!editorContent.bindingDraft.id && message !== ""
                }
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: root.draftRevision !== NiriConfigService.revision
                    message: qsTr(
                                 "Configuration changed. Cancel and reload before saving; your draft has been kept.")
                }
                RowLayout {
                    Layout.fillWidth: true
                    SettingsFormField {
                        id: keyField
                        Layout.fillWidth: true
                        labelText: root.recording && !root.inlineRecording ? qsTr("Press shortcut...") : qsTr(
                                                                                 "Key")
                        text: editorContent.bindingDraft.key
                        readOnly: !editorContent.bindingDraft.managed || root.recording
                    }
                    ShortcutRecorder {
                        target: keyField
                        enabled: root.recording && !root.inlineRecording && inhibitor.active
                        keymap: NiriConfigService.snapshot.keymap || ({})
                        onCaptured: key => {
                            keyField.text = key;
                            root.recording = false;
                        }
                        onCancelled: root.stopRecording()
                        onFailed: reason => {
                            root.recording = false;
                            NiriConfigService.error = reason;
                        }
                    }
                    ActionButton {
                        text: root.recording ? qsTr("Cancel recording") : qsTr("Record key")
                        enabled: editorContent.bindingDraft.managed
                        onClicked: {
                            if (root.recording)
                                root.recording = false;
                            else {
                                keyField.forceActiveFocus();
                                root.recording = true;
                            }
                        }
                    }
                }
                CollapseArea {
                    expanded: editorContent.bindingDraft.parameters === true
                    InlineStatusBanner {
                        Layout.fillWidth: true
                        message: qsTr("Fill in the action parameters before saving")
                    }
                }
                SettingsFormField {
                    id: actionField
                    Layout.fillWidth: true
                    labelText: qsTr("Action expression")
                    text: editorContent.bindingDraft.action
                }
                SettingsFormField {
                    Layout.fillWidth: true
                    labelText: qsTr("Title")
                    text: typeof editorContent.bindingDraft.props["hotkey-overlay-title"] === "string"
                    ? editorContent.bindingDraft.props["hotkey-overlay-title"] : ""
                    onTextEdited: root.change("hotkey-overlay-title", text)
                }
                SettingsActionRow {
                    Layout.fillWidth: true
                    text: qsTr("Advanced options")
                    trailingIconName: root.advanced ? "expand_less" : "expand_more"
                    onClicked: root.advanced = !root.advanced
                }
                CollapseArea {
                    expanded: root.advanced
                    SettingsListGroup {
                        SettingsRow {
                            Layout.fillWidth: true
                            title: qsTr("Repeat while held")
                            trailing: StyledSwitch {
                                checked: root.option("repeat", true)
                                onToggled: root.change("repeat", checked)
                            }
                        }
                        SettingsRow {
                            Layout.fillWidth: true
                            title: qsTr("Allow while locked")
                            trailing: StyledSwitch {
                                enabled: /^\s*(spawn|spawn-sh)\s/.test(actionField.text)
                                checked: root.option("allow-when-locked", false)
                                onToggled: root.change("allow-when-locked", checked)
                            }
                        }
                        ActionButton {
                            visible: root.option("allow-when-locked", undefined) !== undefined
                            text: qsTr("Remove lock option")
                            onClicked: root.unset = root.unset.concat(["allow-when-locked"])
                        }
                        SettingsFormField {
                            Layout.fillWidth: true
                            labelText: qsTr("Minimum interval (ms)")
                            text: String(root.option("cooldown-ms", 0))
                            validator: IntValidator {
                                bottom: 0
                                top: 2147483647
                            }
                            onTextEdited: if (acceptableInput)
                                              root.change("cooldown-ms", Number(text))
                        }
                        SettingsRow {
                            Layout.fillWidth: true
                            title: qsTr("Keep working when apps inhibit shortcuts")
                            trailing: StyledSwitch {
                                checked: !root.option("allow-inhibiting", true)
                                onToggled: root.change("allow-inhibiting", !checked)
                            }
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: Metrics.spacingS
                    layoutDirection: Qt.RightToLeft
                    ActionButton {
                        text: qsTr("Save")
                        filled: true
                        enabled: root.bindsReady && editorContent.bindingDraft.editable && root.draftRevision
                                 === NiriConfigService.revision && keyField.text !== "" && actionField.text
                                 !== "" && (!editorContent.bindingDraft.parameters || actionField.text
                                            !== editorContent.bindingDraft.action)
                        onClicked: {
                            root.recording = false;
                            NiriConfigService.save({
                                                       operation: "save",
                                                       id: editorContent.bindingDraft.id || "",
                                                       revision: root.draftRevision,
                                                       key: keyField.text,
                                                       action: actionField.text,
                                                       patch: root.patch,
                                                       unset: root.unset
                                                   });
                        }
                    }
                    ActionButton {
                        text: qsTr("Cancel")
                        onClicked: root.cancel()
                    }
                    ActionButton {
                        text: editorContent.bindingDraft.override ? qsTr("Remove override") : qsTr("Delete")
                        visible: !!editorContent.bindingDraft.id && editorContent.bindingDraft.managed
                        enabled: root.draftRevision === NiriConfigService.revision
                        onClicked: NiriConfigService.save({
                                                              operation: "delete",
                                                              id: editorContent.bindingDraft.id,
                                                              revision: root.draftRevision
                                                          })
                    }
                }
            }
        }
    }
}

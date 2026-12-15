pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Clavis.Runtime
import qs.Common
import qs.Services

Singleton {
    id: root

    property string generationError: ""
    property string externalGenerationError: ""
    property string generationTemplateId: ""
    property string pendingGenerationTemplateId: ""
    property var pendingGeneration: null
    property bool coreReloaded: false
    property bool generating: false
    property string lastSource: ""
    readonly property bool cursorIntegrationReady: NiriConfigService.ready("cursor")
    readonly property string cursorLastError: NiriConfigService.error
    readonly property bool cursorSyncBusy: NiriConfigService.busy && NiriConfigService.activeFeature
                                           === "cursor"
    property var availableIconThemes: [({
                                            "label": qsTr("System default"),
                                            "value": ""
                                        })]
    property var availableCursorThemes: [({
                                              "label": qsTr("System default"),
                                              "value": ""
                                          })]
    readonly property string systemDefaultIconTheme: IconThemeController.systemThemeName
    readonly property int iconThemeRevision: IconThemeController.revision
    property string systemDefaultCursorTheme: ""

    readonly property bool isNiriSession: NiriConfigService.supported

    function applyConfigToAppearance() {
        Appearance.themeScheme = PersonalizationConfig.themeScheme;
        Appearance.themeMode = PersonalizationConfig.themeMode;
    }

    function setThemeScheme(value) {
        PersonalizationConfig.setThemeScheme(value);
        root.applyConfigToAppearance();
        root.regenerateFromCurrentWallpaper();
    }

    function setColorSpec(value) {
        PersonalizationConfig.setColorSpec(value);
        root.regenerateFromCurrentWallpaper();
    }

    function enabledThemeTemplates() {
        const enabled = [];
        for (const template of ThemeTemplateService.templates) {
            if (template.valid && PersonalizationConfig.isThemeTemplateEnabled(template.id) && enabled.indexOf(
                        template.id) === -1)
                enabled.push(template.id);
        }
        return enabled;
    }

    function setThemeTemplateEnabled(id, enabled) {
        let changed = PersonalizationConfig.setThemeTemplateEnabled(id, enabled);
        if (changed && enabled)
            root.regenerateFromCurrentWallpaper(id);
    }

    function setThemeMode(value) {
        PersonalizationConfig.setThemeMode(value);
        root.applyConfigToAppearance();
        UiPreferences.setDarkMode(PersonalizationConfig.themeMode === "dark");
        root.regenerateFromCurrentWallpaper();
    }

    function setCursorTheme(value) {
        PersonalizationConfig.setCursorTheme(value);
    }

    function setCursorSize(value) {
        PersonalizationConfig.setCursorSize(value);
    }

    function setCursorHideWhenTyping(value) {
        PersonalizationConfig.setCursorHideWhenTyping(value);
    }

    function setCursorHideAfterInactiveMs(value) {
        PersonalizationConfig.setCursorHideAfterInactiveMs(value);
    }

    function setIconTheme(value) {
        PersonalizationConfig.setIconTheme(value);
    }

    function applyIconTheme() {
        if (PersonalizationConfig.ready)
            IconThemeController.setThemeName(PersonalizationConfig.iconTheme);
    }

    function effectiveCursorTheme() {
        return PersonalizationConfig.cursorTheme !== "" ? PersonalizationConfig.cursorTheme :
                                                          root.systemDefaultCursorTheme;
    }

    function unique(values) {
        const result = [];
        const seen = {};
        for (let i = 0; i < values.length; i += 1) {
            const value = String(values[i] || "").trim();
            if (value === "" || seen[value])
                continue;
            seen[value] = true;
            result.push(value);
        }
        return result;
    }

    function dataDirs() {
        const raw = Quickshell.env("XDG_DATA_DIRS") || "";
        const base = raw.trim() !== "" ? raw.split(":") : ["/usr/local/share", "/usr/share"];
        return root.unique(base.concat([Paths.xdgDataHome, "/usr/local/share", "/usr/share"]));
    }

    function hasOption(options, value) {
        for (let i = 0; i < options.length; i += 1) {
            if (options[i].value === value)
                return true;
        }
        return false;
    }

    function defaultOption(label, systemDefault) {
        return {
            "label": systemDefault !== "" ? label + " · " + systemDefault : label,
            "value": ""
        };
    }

    function parseDetectedThemes(output, defaultLabel, currentValue, cursorThemes) {
        let systemDefault = cursorThemes ? "" : root.systemDefaultIconTheme;
        const names = [];
        const lines = String(output || "").split("\n");
        for (let i = 0; i < lines.length; i += 1) {
            const line = lines[i].trim();
            if (line === "")
                continue;
            if (line.indexOf("SYSDEFAULT:") === 0) {
                if (cursorThemes)
                    systemDefault = line.substring(11).trim();
                continue;
            }
            names.push(line);
        }

        if (cursorThemes)
            root.systemDefaultCursorTheme = systemDefault;

        const options = [root.defaultOption(defaultLabel, systemDefault)];
        const sorted = root.unique(names).sort((a, b) => a.localeCompare(b));
        for (let j = 0; j < sorted.length; j += 1)
            options.push({
                             "label": sorted[j],
                             "value": sorted[j]
                         });

        if (currentValue !== "" && !root.hasOption(options, currentValue))
            options.splice(1, 0, {
                               "label": currentValue,
                               "value": currentValue
                           });

        return options;
    }

    function detectAvailableThemes() {
        const paths = root.dataDirs().map(dir => dir + "/icons").concat([Paths.homeDir + "/.icons"]);
        const script = Paths.scriptPath("theme", "list_cursor_icon_themes.sh");
        detectIconThemesProcess.command = ["bash", script, "icon", ...paths];
        detectCursorThemesProcess.command = ["bash", script, "cursor", ...paths];
        detectIconThemesProcess.running = false;
        detectCursorThemesProcess.running = false;
        detectIconThemesProcess.running = true;
        detectCursorThemesProcess.running = true;
    }

    function applyCursorSettings() {
        if (!root.isNiriSession || !PersonalizationConfig.ready)
            return;
        root.generateNiriCursorConfig();
    }

    function generateNiriCursorConfig() {
        if (PersonalizationConfig.ready)
            NiriConfigService.update("cursor");
    }

    function generateFromWallpaper(path, templateId) {
        if (!path || path === "")
            return;

        root.applyConfigToAppearance();
        root.lastSource = path;
        const command = ["bash", Paths.scriptPath("theme", "generate_theme_colors.sh"), "--image", path, "--scheme",
                         PersonalizationConfig.themeScheme, "--spec", PersonalizationConfig.effectiveColorSpec(
                             PersonalizationConfig.themeScheme), "--mode", PersonalizationConfig.themeMode,
                         "--templates", root.enabledThemeTemplates().join(",")];
        root.startGeneration(command, templateId);
    }

    function startGeneration(command, templateId) {
        if (generateColorsProcess.running || !ThemeTemplateService.ready || !PersonalizationConfig.ready) {
            root.pendingGenerationTemplateId = templateId || "";
            root.pendingGeneration = command;
            return;
        }
        root.generationTemplateId = templateId || "";
        root.pendingGenerationTemplateId = "";
        root.pendingGeneration = null;
        root.generationError = "";
        root.externalGenerationError = "";
        root.coreReloaded = false;
        generateColorsProcess.command = command;
        generateColorsProcess.running = true;
    }

    function resumeGeneration() {
        if (!root.pendingGeneration)
            return;
        const command = root.pendingGeneration.slice();
        command[command.indexOf("--templates") + 1] = root.enabledThemeTemplates().join(",");
        command[command.indexOf("--scheme") + 1] = PersonalizationConfig.themeScheme;
        command[command.indexOf("--spec") + 1] = PersonalizationConfig.effectiveColorSpec(
                    PersonalizationConfig.themeScheme);
        command[command.indexOf("--mode") + 1] = PersonalizationConfig.themeMode;
        root.startGeneration(command, root.pendingGenerationTemplateId);
    }

    Connections {
        target: ThemeTemplateService
        function onReadyChanged() {
            if (ThemeTemplateService.ready && root.pendingGeneration)
                root.resumeGeneration();
        }
    }

    function opaqueHexFromColor(value) {
        const color = Qt.color(value);
        const r = Math.round(Math.max(0, Math.min(1, color.r)) * 255).toString(16).padStart(2, "0");
        const g = Math.round(Math.max(0, Math.min(1, color.g)) * 255).toString(16).padStart(2, "0");
        const b = Math.round(Math.max(0, Math.min(1, color.b)) * 255).toString(16).padStart(2, "0");
        return "#" + r + g + b;
    }

    function generateFromColor(value, templateId) {
        if (!value || value === "")
            return;

        const sourceColor = root.opaqueHexFromColor(value);
        root.applyConfigToAppearance();
        root.lastSource = value;
        const command = ["bash", Paths.scriptPath("theme", "generate_theme_colors.sh"), "--color", sourceColor,
                         "--scheme", PersonalizationConfig.themeScheme, "--spec",
                         PersonalizationConfig.effectiveColorSpec(PersonalizationConfig.themeScheme), "--mode",
                         PersonalizationConfig.themeMode, "--templates", root.enabledThemeTemplates().join(
                             ",")];
        root.startGeneration(command, templateId);
    }

    function regenerateFromCurrentWallpaper(templateId) {
        const path = WallpaperService.currentWallpaper || PersonalizationConfig.wallpaperPath;
        if (path && path !== "" && WallpaperService.isImagePath(path))
            root.generateFromWallpaper(path, templateId);
        else if (WallpaperService.primaryColor(path))
            root.generateFromColor(WallpaperService.primaryColor(path), templateId);
    }

    Component.onCompleted: {
        root.applyIconTheme();
        root.applyConfigToAppearance();
        root.detectAvailableThemes();
        root.applyCursorSettings();
        // UiPreferences reads the system scheme on startup. The theme mode
        // is generation configuration, not a request to change the system theme.
    }

    // The core palette is stored per mode (colors-light.json / colors-dark.json).
    // On the first settings load, inspect both probe views; if either file is
    // missing (first run or upgrade from the single-file layout), generate both
    // once from the current wallpaper. The FileViews themselves load once when
    // created, so the probes report their results independently.
    readonly property string paletteDir: Paths.generatedHome + "/clavis"
    property int paletteProbesDone: 0
    property bool paletteHadFailure: false
    property bool paletteProbeStarted: false
    function ensureModePalettes() {
        if (root.paletteProbeStarted)
            return;
        root.paletteProbeStarted = true;
        root.paletteProbesDone = 0;
        root.paletteHadFailure = false;
        be_light.reload();
        be_dark.reload();
    }
    function paletteProbeSettled(ok) {
        if (!root.paletteProbeStarted)
            return;
        if (!ok)
            root.paletteHadFailure = true;
        root.paletteProbesDone += 1;
        if (root.paletteProbesDone >= 2 && root.paletteHadFailure && !root.generating)
            root.regenerateFromCurrentWallpaper();
    }

    FileView {
        id: be_light
        path: root.paletteDir + "/colors-light.json"
        onLoaded: root.paletteProbeSettled(true)
        onLoadFailed: root.paletteProbeSettled(false)
    }
    FileView {
        id: be_dark
        path: root.paletteDir + "/colors-dark.json"
        onLoaded: root.paletteProbeSettled(true)
        onLoadFailed: root.paletteProbeSettled(false)
    }

    Connections {
        target: PersonalizationConfig

        function onThemeSchemeChanged() {
            root.applyConfigToAppearance();
        }

        function onThemeModeChanged() {
            root.applyConfigToAppearance();
        }

        function onSettingsLoaded() {
            root.applyIconTheme();
            if (root.pendingGeneration)
                root.resumeGeneration();
            root.applyCursorSettings();
            root.ensureModePalettes();
        }

        function onIconThemeChanged() {
            root.applyIconTheme();
        }

        function onCursorThemeChanged() {
            root.applyCursorSettings();
        }

        function onCursorSizeChanged() {
            root.applyCursorSettings();
        }

        function onCursorHideWhenTypingChanged() {
            root.applyCursorSettings();
        }

        function onCursorHideAfterInactiveMsChanged() {
            root.applyCursorSettings();
        }
    }

    onSystemDefaultCursorThemeChanged: root.applyCursorSettings()

    Process {
        id: detectIconThemesProcess
        stdout: StdioCollector {
            onStreamFinished: {
                root.availableIconThemes = root.parseDetectedThemes(this.text, qsTr("System default"),
                                                                    PersonalizationConfig.iconTheme, false);
            }
        }
    }

    Process {
        id: detectCursorThemesProcess
        stdout: StdioCollector {
            onStreamFinished: {
                root.availableCursorThemes = root.parseDetectedThemes(this.text, qsTr("System default"),
                                                                      PersonalizationConfig.cursorTheme,
                                                                      true);
            }
        }
    }

    function refreshCursorIntegrationState() {
        NiriConfigService.refresh();
    }

    Process {
        id: generateColorsProcess
        // External terminal templates render in the active appearance mode; the
        // core palette files are both regenerated regardless.
        environment: ({
                          "CLAVIS_THEME_MODE": PersonalizationConfig.themeMode
                      })
        onRunningChanged: if (running)
                              root.generating = true
        stderr: StdioCollector {
            id: generationStderr
        }
        stdout: SplitParser {
            onRead: data => {
                try {
                    const status = JSON.parse(data);
                    if (status.schemaVersion !== 1)
                        return;
                    if (status.event === "core-ready") {
                        root.coreReloaded = true;
                        Appearance.reloadColors();
                    } else if (status.event === "external-error") {
                        root.externalGenerationError += (root.externalGenerationError ? "\n" : "")
                                + status.id + ": " + status.error;
                    } else if (status.event === "core-error") {
                        root.generationError = status.error;
                    }
                } catch (e) {
                    console.warn("Invalid theme generation status:", data);
                }
            }
        }
        onExited: exitCode => {
            root.generating = false;
            root.generationTemplateId = "";
            if ((exitCode === 0 || exitCode === 3) && !root.coreReloaded)
                Appearance.reloadColors();
            if (exitCode !== 0 && exitCode !== 3)
                root.generationError = root.generationError || generationStderr.text.trim() || qsTr(
                            "Failed to generate theme colors");
            if (exitCode === 3 && !root.externalGenerationError)
                root.externalGenerationError = generationStderr.text.trim() || qsTr(
                            "Some theme templates failed to generate");
            if (root.pendingGeneration)
                Qt.callLater(root.resumeGeneration);
        }
    }
}

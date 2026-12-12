pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    // User-configurable family defaults. Keep all family literals in this
    // singleton so components only depend on semantic roles.
    readonly property string defaultUi: "霞鹜文楷"
    readonly property string defaultMono: "JetBrainsMono Nerd Font"
    readonly property string defaultNumeric: root.defaultMono
    readonly property string bundledFamilyName: bundledFont.name || "Google Sans Flex"
    // These preferences are deliberately separate from the effective family
    // properties below. An unavailable saved family is retained for the next
    // run while rendering falls back safely.
    property string configuredUi: ""
    property string configuredMono: ""
    property string configuredNumeric: ""
    property string configuredExpressive: ""
    readonly property string ui: root.resolveFamily(root.configuredUi, root.defaultUi, "")
    readonly property string mono: root.resolveFamily(root.configuredMono, root.defaultMono, "monospace")
    readonly property string numeric: root.resolveFamily(root.configuredNumeric, root.defaultNumeric,
                                                         "monospace")
    readonly property string expressive: root.resolveFamily(root.configuredExpressive, root.bundledFamilyName,
                                                            root.ui)
    // This role is intentionally independent of every user preference. If
    // the bundled file cannot load, Qt's normal font fallback still applies
    // to this family name; the clock must never switch to a user-selected
    // family.
    readonly property string systemClock: root.bundledFamilyName
    readonly property string materialSymbolsRounded: "Material Symbols Rounded"
    readonly property string materialSymbolsOutlined: "Material Symbols Outlined"
    readonly property string simpleIcons: "Simple Icons"
    readonly property bool simpleIconsAvailable: brandFont.status === FontLoader.Ready

    function familyAvailable(family) {
        const value = String(family || "").trim();
        if (value === "")
            return false;

        if (value === root.bundledFamilyName)
            return bundledFont.status === FontLoader.Ready;

        return Qt.fontFamilies().indexOf(value) !== -1;
    }

    function resolveFamily(preferred, fallback, genericFallback) {
        const selected = String(preferred || "").trim();
        if (root.familyAvailable(selected))
            return selected;

        const defaultValue = String(fallback || "").trim();
        if (root.familyAvailable(defaultValue))
            return defaultValue;

        return genericFallback || "";
    }

    function normalizeKnownFamilyAlias(family) {
        const value = String(family || "").trim();
        // Older defaults used this family name. Keep it when actually installed;
        // otherwise resolve that saved default to the available WenKai family.
        if (value === "LXGW WenKai GB Screen" && !root.familyAvailable(value) && root.familyAvailable(
                    root.defaultUi))
            return root.defaultUi;
        return value;
    }

    function setConfiguredFamily(role, family) {
        const value = root.normalizeKnownFamilyAlias(family);
        if (role === "ui")
            root.configuredUi = value;
        else if (role === "mono")
            root.configuredMono = value;
        else if (role === "numeric")
            root.configuredNumeric = value;
        else if (role === "expressive")
            root.configuredExpressive = value;
        else
            return false;
        return true;
    }

    function setConfiguredFamilies(ui, mono, numeric, expressive) {
        root.configuredUi = root.normalizeKnownFamilyAlias(ui);
        root.configuredMono = root.normalizeKnownFamilyAlias(mono);
        root.configuredNumeric = root.normalizeKnownFamilyAlias(numeric);
        root.configuredExpressive = root.normalizeKnownFamilyAlias(expressive);
    }

    // Canvas accepts a CSS font-family string rather than a QML family
    // property. Keep the quoting in one place so a family selected by the
    // user cannot break the drawing command.
    function cssFamily(family) {
        return "\"" + String(family || "").replace(/\\/g, "\\\\").replace(/\"/g, "\\\"") + "\"";
    }

    FontLoader {
        id: bundledFont

        source: Paths.fileUrl(Paths.fontsDir + "/google-sans-flex/" + "GoogleSansFlex-VariableFont_"
                              + "GRAD,ROND,opsz,slnt,wdth,wght.ttf")
    }

    FontLoader {
        id: brandFont

        source: Paths.fileUrl(Paths.fontsDir + "/simple-icons/SimpleIcons.ttf")
    }
}

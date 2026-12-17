.pragma library

// The shell's public IDs remain stable even when a page moves to another category.
var categories = ["network-internet", "devices", "apps", "notifications", "sound", "modes", "display",
                  "storage", "system", "about", "security", "privacy", "location", "accounts", "safety", "accessibility"];

function category(id) {
    if (categories.includes(id)) return id;
    switch (id) {
    case "network-internet.hotspot": case "network-internet.hotspot.settings":
    case "general.network": case "wired": return "network-internet";
    case "general.connected-devices": case "general.bluetooth-pairing": case "bluetooth-device": return "devices";
    case "apps.management": case "general.default-apps": case "general.autostart": case "general.spotlight": return "apps";
    case "general.displays": case "general.displays.configuration": case "general.displays.gamma":
    case "eye-comfort": case "wallpaper": case "theme": case "keystone": case "keystone.horizontal-clock":
    case "general.effects": return "display";
    case "account": case "cloud": case "backup": return "accounts";
    default: return "system";
    }
}

function placeholder(id) {
    switch (id) {
    case "modes": return { title: qsTranslate("SettingsNavigation", "Modes"), icon: "tune" };
    case "storage": return { title: qsTranslate("SettingsNavigation", "Storage"), icon: "hard_drive" };
    case "privacy": return { title: qsTranslate("SettingsNavigation", "Privacy"), icon: "shield" };
    case "location": return { title: qsTranslate("SettingsNavigation", "Location"), icon: "location_on" };
    case "safety": return { title: qsTranslate("SettingsNavigation", "Safety & emergency"), icon: "emergency" };
    case "accessibility": return { title: qsTranslate("SettingsNavigation", "Accessibility"), icon: "accessibility" };
    default: return null;
    }
}

function legacy(id) {
    switch (id) {
    case "network": case "connected-devices": case "shortcuts": case "language-region": return "general." + id;
    default: return id;
    }
}

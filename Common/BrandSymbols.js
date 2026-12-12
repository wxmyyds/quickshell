.pragma library

// Simple Icons code points for bundled brand marks. Keep this map explicit so
// components never guess a code point; unknown styles fall back to text.
const glyphs = {
    "arch": "\uead7",
    "linux": "\uf0aa",
    "ubuntu": "\uf651",
    "debian": "\uecdc",
    "fedora": "\uedcb",
    "nixos": "\uf1ea",
    "linuxmint": "\uf0ad",
    "gentoo": "\uee52",
    "steam": "\uf533",
    "apple": "\ueac6",
    "googlechrome": "\ueea0"
};

function glyph(style) {
    const value = String(style || "").trim().toLowerCase();
    return glyphs[value] || "";
}

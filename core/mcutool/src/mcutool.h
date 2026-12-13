#pragma once

#include <cstdint>
#include <map>
#include <string>

#include <QString>

namespace clavis::mcu {

using RoleMap = std::map<std::string, std::string>; // snake_case role -> #rrggbb

// Extract the theme seed from an image: decode (Qt), quantize (Celebi) and
// rank (official MCU Score). Returns false when the image cannot be decoded.
bool seedFromImage(const QString &path, uint32_t *argb, QString *error);

// Parse an explicit seed color (#rrggbb or #aarrggbb).
bool seedFromColorString(const QString &hex, uint32_t *argb);

// Generate the full Material 3 role set for one seed and light/dark mode.
RoleMap generateRoles(uint32_t seed, const QString &scheme, bool dark, int spec, double contrast);

// Render a matugen-style template. Supports {{colors.<role>.default.hex}} (a
// missing .default/.hex suffix is tolerated) and the optional
// "| auto_lightness: N" filter. Returns false on malformed input: an
// unterminated "{{", an unknown role, or an unsupported filter/format.
// Matches matugen, which rejects templates it cannot resolve.
bool renderTemplate(const QString &text, const RoleMap &roles, QString *output, QString *error);

// matugen "auto_lightness": HSL lightness below 50% is raised by amount, above
// is lowered by amount (percent of the 0..255 range), matching matugen.
std::string autoLightness(const std::string &hex, double amount);

} // namespace clavis::mcu

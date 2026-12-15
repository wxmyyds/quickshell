#include "mcutool.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

#include <QColor>
#include <QImage>
#include <QImageReader>

// Upstream C++ MCU (2021 building blocks: HCT, quantization, scoring).
#include "cpp/cam/hct.h"
#include "cpp/quantize/celebi.h"
#include "cpp/score/score.h"
#include "cpp/utils/utils.h"

// Cirrus C++ port of the official TypeScript dynamic-color specs (2021/2025).
#include "cirrus/color_spec.h"
#include "cirrus/dynamic_scheme.h"

namespace clavis::mcu {
namespace {

namespace mcu = material_color_utilities;
namespace ts = material_color_utilities::ts;

constexpr int kDecodeEdge = 128; // MD3 recommends ~112-128 px for quantization.
constexpr int kQuantizeColors = 128;

// Keep the JSON keys and their virtual spec accessors in one checked table.
struct RoleEntry {
    const char *key;
    const ts::DynamicColor &(ts::ColorSpec2021::*accessor)() const;
};

constexpr RoleEntry kRoles[] = {
    {"background", &ts::ColorSpec2021::background},
    {"on_background", &ts::ColorSpec2021::onBackground},
    {"surface", &ts::ColorSpec2021::surface},
    {"on_surface", &ts::ColorSpec2021::onSurface},
    {"surface_variant", &ts::ColorSpec2021::surfaceVariant},
    {"on_surface_variant", &ts::ColorSpec2021::onSurfaceVariant},
    {"surface_dim", &ts::ColorSpec2021::surfaceDim},
    {"surface_bright", &ts::ColorSpec2021::surfaceBright},
    {"surface_container_lowest", &ts::ColorSpec2021::surfaceContainerLowest},
    {"surface_container_low", &ts::ColorSpec2021::surfaceContainerLow},
    {"surface_container", &ts::ColorSpec2021::surfaceContainer},
    {"surface_container_high", &ts::ColorSpec2021::surfaceContainerHigh},
    {"surface_container_highest", &ts::ColorSpec2021::surfaceContainerHighest},
    {"surface_tint", &ts::ColorSpec2021::surfaceTint},
    {"inverse_surface", &ts::ColorSpec2021::inverseSurface},
    {"inverse_on_surface", &ts::ColorSpec2021::inverseOnSurface},
    {"inverse_primary", &ts::ColorSpec2021::inversePrimary},
    {"outline", &ts::ColorSpec2021::outline},
    {"outline_variant", &ts::ColorSpec2021::outlineVariant},
    {"scrim", &ts::ColorSpec2021::scrim},
    {"shadow", &ts::ColorSpec2021::shadow},
    {"primary", &ts::ColorSpec2021::primary},
    {"on_primary", &ts::ColorSpec2021::onPrimary},
    {"primary_container", &ts::ColorSpec2021::primaryContainer},
    {"on_primary_container", &ts::ColorSpec2021::onPrimaryContainer},
    {"primary_fixed", &ts::ColorSpec2021::primaryFixed},
    {"primary_fixed_dim", &ts::ColorSpec2021::primaryFixedDim},
    {"on_primary_fixed", &ts::ColorSpec2021::onPrimaryFixed},
    {"on_primary_fixed_variant", &ts::ColorSpec2021::onPrimaryFixedVariant},
    {"secondary", &ts::ColorSpec2021::secondary},
    {"on_secondary", &ts::ColorSpec2021::onSecondary},
    {"secondary_container", &ts::ColorSpec2021::secondaryContainer},
    {"on_secondary_container", &ts::ColorSpec2021::onSecondaryContainer},
    {"secondary_fixed", &ts::ColorSpec2021::secondaryFixed},
    {"secondary_fixed_dim", &ts::ColorSpec2021::secondaryFixedDim},
    {"on_secondary_fixed", &ts::ColorSpec2021::onSecondaryFixed},
    {"on_secondary_fixed_variant", &ts::ColorSpec2021::onSecondaryFixedVariant},
    {"tertiary", &ts::ColorSpec2021::tertiary},
    {"on_tertiary", &ts::ColorSpec2021::onTertiary},
    {"tertiary_container", &ts::ColorSpec2021::tertiaryContainer},
    {"on_tertiary_container", &ts::ColorSpec2021::onTertiaryContainer},
    {"tertiary_fixed", &ts::ColorSpec2021::tertiaryFixed},
    {"tertiary_fixed_dim", &ts::ColorSpec2021::tertiaryFixedDim},
    {"on_tertiary_fixed", &ts::ColorSpec2021::onTertiaryFixed},
    {"on_tertiary_fixed_variant", &ts::ColorSpec2021::onTertiaryFixedVariant},
    {"error", &ts::ColorSpec2021::error},
    {"on_error", &ts::ColorSpec2021::onError},
    {"error_container", &ts::ColorSpec2021::errorContainer},
    {"on_error_container", &ts::ColorSpec2021::onErrorContainer},
};

ts::Variant variantForScheme(const QString &scheme)
{
    if (scheme == QStringLiteral("scheme-vibrant"))
        return ts::Variant::kVibrant;
    if (scheme == QStringLiteral("scheme-expressive"))
        return ts::Variant::kExpressive;
    if (scheme == QStringLiteral("scheme-content"))
        return ts::Variant::kContent;
    if (scheme == QStringLiteral("scheme-fidelity"))
        return ts::Variant::kFidelity;
    if (scheme == QStringLiteral("scheme-monochrome"))
        return ts::Variant::kMonochrome;
    if (scheme == QStringLiteral("scheme-neutral"))
        return ts::Variant::kNeutral;
    if (scheme == QStringLiteral("scheme-rainbow"))
        return ts::Variant::kRainbow;
    if (scheme == QStringLiteral("scheme-fruit-salad"))
        return ts::Variant::kFruitSalad;
    return ts::Variant::kTonalSpot; // scheme-tonal-spot (default)
}

QString hex6(uint32_t argb) { return QStringLiteral("#%1").arg(argb & 0xffffff, 6, 16, QLatin1Char('0')); }

int hexNibble(QChar c)
{
    const char ch = c.toLatin1();
    if (ch >= '0' && ch <= '9')
        return ch - '0';
    if (ch >= 'a' && ch <= 'f')
        return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F')
        return ch - 'A' + 10;
    return -1;
}

} // namespace

bool seedFromImage(const QString &path, uint32_t *argb, QString *error)
{
    QImageReader reader(path);
    reader.setAutoTransform(true);
    const QSize size = reader.size();
    if (size.isValid()) {
        reader.setScaledSize(size.scaled(kDecodeEdge, kDecodeEdge, Qt::KeepAspectRatio));
    }
    QImage image = reader.read();
    if (image.isNull()) {
        if (error != nullptr) {
            *error = QStringLiteral("failed to decode image: %1").arg(reader.errorString());
        }
        return false;
    }
    if (image.width() > kDecodeEdge || image.height() > kDecodeEdge) {
        image = image.scaled(kDecodeEdge, kDecodeEdge, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    image = image.convertToFormat(QImage::Format_ARGB32);

    std::vector<mcu::Argb> pixels;
    pixels.reserve(static_cast<std::size_t>(image.width()) * image.height());
    for (int y = 0; y < image.height(); ++y) {
        const auto *line = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            pixels.push_back(static_cast<mcu::Argb>(line[x]) | 0xff000000u);
        }
    }

    const mcu::QuantizerResult quantized = mcu::QuantizeCelebi(pixels, kQuantizeColors);
    if (quantized.color_to_count.empty()) {
        if (error != nullptr)
            *error = QStringLiteral("image quantization produced no colors");
        return false;
    }

    // Official MCU score: the same ranking Android's wallpaper picker uses, so the
    // seed matches InstallerX / dynamic color on the same image.
    const std::vector<mcu::Argb> ranked = mcu::RankedSuggestions(quantized.color_to_count, {});
    *argb = ranked.empty() ? 0xff4285f4u : ranked.front();
    return true;
}

bool seedFromColorString(const QString &hex, uint32_t *argb)
{
    QString value = hex.trimmed();
    if (value.startsWith(QLatin1Char('#')))
        value.remove(0, 1);
    if (value.size() != 6 && value.size() != 8)
        return false;
    uint32_t parsed = 0;
    for (const QChar c : value) {
        const int nibble = hexNibble(c);
        if (nibble < 0)
            return false;
        parsed = (parsed << 4) | static_cast<uint32_t>(nibble);
    }
    *argb = value.size() == 6 ? (parsed | 0xff000000u) : parsed;
    return true;
}

RoleMap generateRoles(uint32_t seed, const QString &scheme, bool dark, int spec, double contrast)
{
    ts::Variant variant = variantForScheme(scheme);

    const ts::SpecVersion spec_version = spec == 2021 ? ts::SpecVersion::k2021 : ts::SpecVersion::k2025;
    ts::DynamicScheme dynamic(mcu::Hct(seed | 0xff000000u), variant, dark, contrast, spec_version);
    const ts::ColorSpec2021 &spec_ref = ts::SpecFor(dynamic);

    RoleMap roles;
    for (const RoleEntry &role : kRoles) {
        const auto &color = (spec_ref.*role.accessor)();
        roles[role.key] = hex6(color.GetArgb(dynamic)).toStdString();
    }
    return roles;
}

bool renderTemplate(const QString &text, const std::map<std::string, std::string> &roles, QString *output,
                    QString *error)
{
    QString out;
    int i = 0;
    const int n = text.size();
    while (i < n) {
        const int open = text.indexOf(QStringLiteral("{{"), i);
        if (open < 0) {
            out += text.mid(i);
            break;
        }
        const int close = text.indexOf(QStringLiteral("}}"), open + 2);
        if (close < 0) {
            if (error != nullptr)
                *error =
                    QStringLiteral("unterminated template expression: %1").arg(text.mid(open, 40).trimmed());
            return false;
        }
        out += text.mid(i, open - i);
        const QString token = text.mid(open + 2, close - (open + 2)).trimmed();
        if (!token.startsWith(QStringLiteral("colors."))) {
            if (error != nullptr)
                *error = QStringLiteral("unsupported template expression: %1").arg(token);
            return false;
        }
        QString rest = token.mid(QStringLiteral("colors.").size());
        double filter_amount = 0.0;
        bool has_filter = false;
        const int pipe = rest.indexOf(QLatin1Char('|'));
        if (pipe >= 0) {
            const QString filter = rest.mid(pipe + 1).trimmed();
            rest = rest.left(pipe).trimmed();
            const int colon = filter.indexOf(QLatin1Char(':'));
            const QString name = colon >= 0 ? filter.left(colon).trimmed() : filter;
            if (name != QStringLiteral("auto_lightness")) {
                if (error != nullptr)
                    *error = QStringLiteral("unsupported template filter: %1").arg(name);
                return false;
            }
            bool ok = false;
            if (colon >= 0)
                filter_amount = filter.mid(colon + 1).trimmed().toDouble(&ok);
            if (!ok || !std::isfinite(filter_amount)) {
                if (error != nullptr)
                    *error = QStringLiteral("invalid auto_lightness amount: %1").arg(filter);
                return false;
            }
            has_filter = true;
        }
        const int dot = rest.indexOf(QLatin1Char('.'));
        const QString role_name = rest.left(dot);
        const QString suffix = rest.mid(role_name.size());
        if (!suffix.isEmpty() && suffix != ".default.hex" && suffix != ".hex" && suffix != ".default") {
            if (error != nullptr)
                *error = QStringLiteral("unsupported color format: %1").arg(rest);
            return false;
        }
        const auto it = roles.find(role_name.toStdString());
        if (it == roles.end()) {
            if (error != nullptr)
                *error = QStringLiteral("unknown color role: %1").arg(role_name);
            return false;
        }
        out += has_filter ? QString::fromStdString(autoLightness(it->second, filter_amount))
                          : QString::fromStdString(it->second);
        i = close + 2;
    }
    if (output != nullptr)
        *output = out;
    return true;
}

std::string autoLightness(const std::string &hex, double amount)
{
    QString value = QString::fromStdString(hex).trimmed();
    if (value.startsWith(QLatin1Char('#')))
        value.remove(0, 1);
    if (value.size() != 6)
        return hex;
    const QColor color(QStringLiteral("#") + value);
    if (!color.isValid())
        return hex;

    float h = 0.0f;
    float s = 0.0f;
    float l = 0.0f;
    float a = 0.0f;
    color.getHslF(&h, &s, &l, &a);

    // Threshold 50% lightness; add or subtract `amount` percentage points
    // (amount/100), not amount/255.
    const float delta = static_cast<float>(amount / 100.0);
    l += (l < 0.5f) ? delta : -delta;
    l = std::clamp(l, 0.0f, 1.0f);

    QColor adjusted = QColor::fromHslF(h, std::clamp(s, 0.0f, 1.0f), l);
    return hex6(static_cast<uint32_t>(adjusted.rgb())).toStdString();
}

} // namespace clavis::mcu

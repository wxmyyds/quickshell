#include <QtTest>

#include <algorithm>
#include <cmath>
#include <cstdint>

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonValue>
#include <QString>

#include "mcutool.h"

// Verifies that the bundled C++ port produces the same Material 3 roles as the
// official material-color-utilities build (tests/data/mcu_reference.json was
// generated from the upstream JavaScript package). A single channel may differ
// by one due to floating-point rounding; that is the port's documented bound.

namespace {

int channelDiff(const QString &a, const QString &b)
{
    const int av = a.mid(1).toInt(nullptr, 16);
    const int bv = b.mid(1).toInt(nullptr, 16);
    int worst = 0;
    for (int shift = 0; shift <= 16; shift += 8) {
        const int ca = (av >> shift) & 0xff;
        const int cb = (bv >> shift) & 0xff;
        worst = std::max(worst, std::abs(ca - cb));
    }
    return worst;
}

} // namespace

class McuColorTest : public QObject {
    Q_OBJECT

  private slots:
    void rolesMatchOfficialReference()
    {
        QFile file(QStringLiteral(CLAVIS_MCU_REFERENCE));
        QVERIFY2(file.open(QIODevice::ReadOnly), qPrintable(file.errorString()));
        const QJsonObject root = QJsonDocument::fromJson(file.readAll()).object();
        const QJsonArray cases = root["cases"].toArray();
        QVERIFY(!cases.isEmpty());

        int checked = 0;
        for (const QJsonValue &caseValue : cases) {
            const QJsonObject c = caseValue.toObject();
            const QString seed = c["seed"].toString();
            const bool dark = c["dark"].toBool();
            const int spec = c["spec"].toString().toInt();
            uint32_t argb = 0;
            QVERIFY(clavis::mcu::seedFromColorString(seed, &argb));
            const clavis::mcu::RoleMap roles =
                clavis::mcu::generateRoles(argb, c["scheme"].toString(), dark, spec, 0.0);

            const QJsonObject expected = c["roles"].toObject();
            for (auto it = expected.begin(); it != expected.end(); ++it) {
                const auto got = roles.find(it.key().toStdString());
                QVERIFY2(got != roles.end(), qPrintable("missing role " + it.key()));
                const QString produced = QString::fromStdString(got->second);
                const QString want = it.value().toString();
                const int diff = channelDiff(produced, want);
                const QString context =
                    QStringLiteral("seed %1 spec %2 dark %3 role %4: got %5 want %6 (diff %7)")
                        .arg(seed)
                        .arg(spec)
                        .arg(dark ? QStringLiteral("true") : QStringLiteral("false"))
                        .arg(it.key(), produced, want)
                        .arg(diff);
                QVERIFY2(diff <= 1, qPrintable(context));
                ++checked;
            }
        }
        QVERIFY(checked >= 49 * 12);
    }

    void renderTemplateResolvesAndRejects()
    {
        clavis::mcu::RoleMap roles;
        roles["primary"] = "#6750a4";
        roles["tertiary"] = "#7d5260";

        QString out;
        QString error;
        QVERIFY(clavis::mcu::renderTemplate(
            QStringLiteral("a={{colors.primary.default.hex}} b={{ colors.tertiary.default.hex }}"), roles,
            &out, &error));
        QCOMPARE(out, QStringLiteral("a=#6750a4 b=#7d5260"));

        out.clear();
        QVERIFY(clavis::mcu::renderTemplate(QStringLiteral("{{colors.primary.default.hex}}"), roles, &out,
                                            &error));
        QCOMPARE(out, QStringLiteral("#6750a4"));

        QVERIFY(clavis::mcu::renderTemplate(QStringLiteral("{{colors.primary}}"), roles, &out, &error));
        QCOMPARE(out, QStringLiteral("#6750a4"));
        for (const auto &token : {"primary.default.rgb", "primary.hex.extra", "primary | auto_lightness",
                                  "primary | auto_lightness: nope", "primary | auto_lightness: nan"}) {
            error.clear();
            QVERIFY(!clavis::mcu::renderTemplate(QStringLiteral("{{colors.%1}}").arg(token), roles, &out,
                                                 &error));
            QVERIFY(!error.isEmpty());
        }

        // Unterminated expression, unknown role and unsupported filter must fail.
        QVERIFY(!clavis::mcu::renderTemplate(QStringLiteral("{{colors.primary.default.hex"), roles, &out,
                                             &error));
        QVERIFY(!error.isEmpty());
        QVERIFY(
            !clavis::mcu::renderTemplate(QStringLiteral("{{colors.nope.default.hex}}"), roles, &out, &error));
        QVERIFY(!clavis::mcu::renderTemplate(QStringLiteral("{{colors.primary.default.hex | darken: 10}}"),
                                             roles, &out, &error));
    }

    void autoLightnessMatchesReference()
    {
        // amount is in percentage points (amount/100), not 0..255; lightness is
        // raised below 50% and lowered above it. Expected values were produced by
        // the reference implementation with the same input colors.
        auto close = [](const std::string &got, const std::string &want) {
            for (int i = 1; i <= 5; i += 2) {
                const int g = QString::fromStdString(got).mid(i, 2).toInt(nullptr, 16);
                const int w = QString::fromStdString(want).mid(i, 2).toInt(nullptr, 16);
                if (std::abs(g - w) > 2)
                    return false;
            }
            return true;
        };
        QVERIFY(close(clavis::mcu::autoLightness("#cbc2db", 30.0), "#7962a2"));
        QVERIFY(close(clavis::mcu::autoLightness("#efb8c8", 30.0), "#d33b67"));
        QVERIFY(close(clavis::mcu::autoLightness("#ffb4ab", 30.0), "#ff2b12"));
        QVERIFY(close(clavis::mcu::autoLightness("#e9ddff", 30.0), "#8644ff"));
        QVERIFY(close(clavis::mcu::autoLightness("#ffd9e3", 20.0), "#ff7398"));
        QVERIFY(close(clavis::mcu::autoLightness("#7e5260", 30.0), "#c4a5af"));
    }
};

QTEST_MAIN(McuColorTest)
#include "mcu_color_test.moc"

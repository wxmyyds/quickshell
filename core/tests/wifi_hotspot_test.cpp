#include "wifi_hotspot.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusVirtualObject>
#include <QDBusConnectionInterface>
#include <QDBusPendingCallWatcher>
#include <QSignalSpy>
#include <QTest>
#include <memory>

namespace {
using Path = QDBusObjectPath;
using Settings = QMap<QString, QVariantMap>;
using Objects = QMap<Path, Settings>;
const QString nm = "org.freedesktop.NetworkManager";
const QString root = "/org/freedesktop/NetworkManager";
const QString device = root + "/Devices/1";
const QString home = root + "/Settings/1";
const QString profile = root + "/Settings/2";
const QString station = root + "/ActiveConnection/1";
const QString hotspot = root + "/ActiveConnection/2";
const QString wireless = "802-11-wireless";
const QString security = wireless + "-security";

QVariant path(const QString &value) { return QVariant::fromValue(Path(value)); }

// A private bus, with the same object manager and method signatures as NetworkManager.
class Network : public QDBusVirtualObject {
  public:
    explicit Network(QDBusConnection connection) : bus(connection) {}
    QDBusConnection bus;
    Objects objects;
    Settings request;
    QVariantMap options;
    QString stopped;
    QString restored;
    QString rejection;
    bool replaced = false;
    bool stall = false;
    bool duplicate = false;

    void reset()
    {
        request.clear();
        options.clear();
        stopped.clear();
        restored.clear();
        rejection.clear();
        replaced = stall = duplicate = false;
        objects.clear();
        objects[Path(root)][nm] = {
            {"WirelessEnabled", true}, {"WirelessHardwareEnabled", true}, {"NetworkingEnabled", true}};
        objects[Path(home)][nm + ".Settings.Connection"] = {{"Flags", 0u}};
        auto &wifi = objects[Path(device)];
        wifi[nm + ".Device"] = {{"DeviceType", 2u}, {"Managed", true}, {"Interface", "wlan0"}};
        wifi[nm + ".Device.Wireless"] = {{"WirelessCapabilities", 0x68u}};
        associate(station, 2);
    }

    void associate(const QString &active, uint state)
    {
        const bool ap = active == hotspot;
        const bool idle = active == "/";
        objects.remove(Path(station));
        objects.remove(Path(hotspot));
        auto &dev = objects[Path(device)][nm + ".Device"];
        dev["ActiveConnection"] = path(active);
        dev["State"] = idle ? 30u : state == 2 ? 100u : 50u;
        objects[Path(device)][nm + ".Device.Wireless"]["Mode"] = ap ? 3u : 2u;
        if (!idle) {
            objects[Path(active)][nm + ".Connection.Active"] = {
                {"State", state},
                {"Connection", path(ap ? profile : home)},
                {"Type", wireless},
                {"Uuid", ap ? request.value("connection").value("uuid").toString() : "station-uuid"}};
        }
        if (ap)
            objects[Path(profile)][nm + ".Settings.Connection"] = {{"Flags", 5u}};
        else
            objects.remove(Path(profile));
        notify(device, nm + ".Device", dev);
        if (!idle)
            notify(active, nm + ".Connection.Active", {{"State", state}});
    }

    void notify(const QString &object, const QString &interface, const QVariantMap &values)
    {
        auto signal =
            QDBusMessage::createSignal(object, "org.freedesktop.DBus.Properties", "PropertiesChanged");
        signal << interface << values << QStringList{};
        bus.send(signal);
    }

    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &call, const QDBusConnection &connection) override
    {
        const auto args = call.arguments();
        if (call.path() == "/org/freedesktop" && call.interface() == "org.freedesktop.DBus.ObjectManager" &&
            call.member() == "GetManagedObjects")
            return connection.send(call.createReply(QVariant::fromValue(objects)));
        if (call.path() != root || call.interface() != nm)
            return false;
        if (!rejection.isEmpty())
            return connection.send(call.createErrorReply(rejection, "secret echoed: testpass"));
        if (call.member() == "AddAndActivateConnection2" && call.signature() == "a{sa{sv}}ooa{sv}" &&
            args.at(1) == path(device) && args.at(2) == path("/")) {
            duplicate = !request.isEmpty();
            request = qdbus_cast<Settings>(args.first());
            options = qdbus_cast<QVariantMap>(args.last());
            if (stall) {
                call.setDelayedReply(true);
                return true;
            }
            associate(hotspot, 1);
            return connection.send(
                call.createReply(QVariantList{path(profile), path(hotspot), QVariantMap{}}));
        }
        if (call.member() == "DeactivateConnection" && call.signature() == "o") {
            stopped = args.first().value<Path>().path();
            if (stopped == hotspot)
                associate(replaced ? station : "/", 2);
            return connection.send(call.createReply());
        }
        if (call.member() == "ActivateConnection" && call.signature() == "ooo" &&
            args.at(1) == path(device) && args.at(2) == path("/")) {
            restored = args.first().value<Path>().path();
            associate(station, 2);
            return connection.send(call.createReply(path(station)));
        }
        return false;
    }
};
} // namespace

class WifiHotspotTest : public QObject {
    Q_OBJECT
    std::unique_ptr<Network> network;

  private slots:
    void initTestCase()
    {
        qDBusRegisterMetaType<Settings>();
        qDBusRegisterMetaType<Objects>();
        const auto address = qgetenv("DBUS_SYSTEM_BUS_ADDRESS");
        QVERIFY(address.startsWith("unix:"));
        QCOMPARE(address, qgetenv("DBUS_SESSION_BUS_ADDRESS"));
        network =
            std::make_unique<Network>(QDBusConnection::connectToBus(QString::fromUtf8(address), "fake"));
        QVERIFY(
            network->bus.registerVirtualObject("/org/freedesktop", network.get(), QDBusConnection::SubPath));
        QVERIFY(network->bus.registerService(nm));
        const auto client = QDBusConnection::systemBus();
        QVERIFY2(client.isConnected(), qPrintable(client.lastError().message()));
        const auto owner = client.interface()->serviceOwner(nm);
        QVERIFY2(owner.isValid(), qPrintable(owner.error().message()));
        QCOMPARE(owner.value(), network->bus.baseService());
        network->reset();
        const auto query = QDBusMessage::createMethodCall(
            owner.value(), "/org/freedesktop", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects");
        QDBusPendingCallWatcher probe(client.asyncCall(query));
        QTRY_VERIFY(probe.isFinished());
        QVERIFY2(!probe.isError(), qPrintable(probe.error().message()));
        QCOMPARE(client.interface()->serviceOwner(nm).value(), owner.value());
        QCOMPARE(probe.reply().signature(), QString("a{oa{sa{sv}}}"));
        const auto objects = qdbus_cast<Objects>(probe.reply().arguments().first());
        QCOMPARE(
            objects.value(Path(device)).value(nm + ".Device").value("ActiveConnection").value<Path>().path(),
            station);
        QCOMPARE(objects.value(Path(station))
                     .value(nm + ".Connection.Active")
                     .value("Connection")
                     .value<Path>()
                     .path(),
                 home);
        QCOMPARE(
            objects.value(Path(device)).value(nm + ".Device.Wireless").value("WirelessCapabilities").toUInt(),
            0x68u);
    }

    void cleanupTestCase()
    {
        network.reset();
        QDBusConnection::disconnectFromBus("fake");
    }

    void init() { network->reset(); }

    void invalidInputNeverCreatesAConnection()
    {
        WifiHotspot page;
        QVERIFY(!page.monitoring());
        page.setMonitoring(true);
        QTRY_VERIFY2(page.available(), qPrintable(page.error()));
        for (const auto &name : QStringList{"", QString(11, QChar(0x754c))}) {
            page.start(name, "testpass");
            QCOMPARE(page.error(), QString("invalid-ssid"));
            QVERIFY(!page.busy());
        }
        for (const auto &key :
             QStringList{"1234567", "abcdefg\n", "abcdefg\x7f", "1234567é", QString(64, 'x')}) {
            page.start("A", key);
            QCOMPARE(page.error(), QString("invalid-password"));
            QVERIFY(!page.busy());
        }
        QVERIFY(network->request.isEmpty());
    }

    void volatileWpa2AndReopen()
    {
        const QString name = QString(10, QChar(0x754c)) + "ab";
        const QString key = " " + QString(61, 'x') + "~";
        {
            WifiHotspot page;
            page.setMonitoring(true);
            QTRY_VERIFY(page.available());
            QCOMPARE(page.interfaceName(), QString("wlan0"));
            page.start(name, key);
            page.start("other", "testpass");
            QTRY_VERIFY(!network->request.isEmpty());
            QVERIFY(page.busy());
            QVERIFY(!page.active());
            const auto settings = network->request;
            QCOMPARE(network->options.value("persist").toString(), QString("volatile"));
            QCOMPARE(settings.value("connection").value("autoconnect"), QVariant(false));
            QCOMPARE(settings.value(wireless).value("ssid").toByteArray(), name.toUtf8());
            QCOMPARE(settings.value(wireless).value("mode").toString(), QString("ap"));
            QCOMPARE(settings.value(security).value("key-mgmt").toString(), QString("wpa-psk"));
            QCOMPARE(settings.value(security).value("proto").toStringList(), QStringList{"rsn"});
            QVERIFY(settings.value(security).value("psk").toString() == key);
            QCOMPARE(settings.value(security).value("psk-flags").toUInt(), 2u);
            QCOMPARE(settings.value("ipv4").value("method").toString(), QString("shared"));
            network->associate(hotspot, 2);
            QTRY_VERIFY(page.active() && !page.busy());
            QVERIFY(!network->duplicate);
            page.setMonitoring(false);
        }
        WifiHotspot reopened;
        reopened.setMonitoring(true);
        QTRY_VERIFY(reopened.active());
        QCOMPARE(reopened.ssid(), name);
        reopened.stop();
        reopened.stop();
        QTRY_COMPARE(network->restored, home);
        QTRY_VERIFY(!reopened.active() && !reopened.busy());
        QCOMPARE(network->stopped, hotspot);
        QVERIFY(reopened.error().isEmpty());
    }

    void refusalDoesNotExposeSecretsOrReplaceTheStation()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        network->rejection = nm + ".PermissionDenied";
        page.start("A", "testpass");
        QTRY_COMPARE(page.error(), QString("permission-denied"));
        QVERIFY(!page.active() && !page.busy());
        QVERIFY(network->stopped.isEmpty() && network->restored.isEmpty());
    }

    void activationFailureRestoresTheStation()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        network->associate("/", 0);
        QTRY_COMPARE(network->restored, home);
        QTRY_VERIFY(!page.busy());
        QVERIFY(!page.active());
        QCOMPARE(page.error(), QString("activation-failed"));
    }

    void foreignApIsNeverOursEvenWithTheSamePath()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        network->associate(hotspot, 2);
        QTRY_VERIFY(page.active());
        network->request["connection"]["uuid"] = "foreign-uuid";
        network->associate(hotspot, 2);
        QTRY_VERIFY(!page.active() && !page.available());
        page.stop();
        QVERIFY(!page.busy());
        QVERIFY(network->stopped.isEmpty() && network->restored.isEmpty());
    }

    void doNotOverrideAnExternalReconnect()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        network->associate(hotspot, 2);
        QTRY_VERIFY(page.active());
        network->replaced = true;
        page.stop();
        QTRY_VERIFY(!page.busy() && !page.active());
        QCOMPARE(network->stopped, hotspot);
        QVERIFY(network->restored.isEmpty());
    }

    void radioChangesAndUnsupportedAdapters()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        auto &radio = network->objects[Path(root)][nm];
        radio["WirelessEnabled"] = false;
        network->notify(root, nm, radio);
        QTRY_VERIFY(!page.available());
        page.setMonitoring(false);
        network->objects[Path(root)][nm]["WirelessEnabled"] = true;
        auto &wifi = network->objects[Path(device)][nm + ".Device.Wireless"];
        wifi["WirelessCapabilities"] = 0x28u;
        page.setMonitoring(true);
        QSignalSpy observed(&page, &WifiHotspot::changed);
        QTRY_VERIFY(!observed.isEmpty());
        QVERIFY(!page.available());
        page.start("A", "testpass");
        QCOMPARE(page.error(), QString("unavailable"));
        QVERIFY(network->request.isEmpty());
        network->objects[Path(device)][nm + ".Device.Wireless"]["WirelessCapabilities"] = 0x68u;
        network->notify(device, nm + ".Device.Wireless", {{"WirelessCapabilities", 0x68u}});
        QTRY_VERIFY(page.available());
    }

    void stopDeniedKeepsControl()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        network->associate(hotspot, 2);
        QTRY_VERIFY(page.active());
        network->rejection = "org.freedesktop.DBus.Error.AccessDenied";
        page.stop();
        QTRY_COMPARE(page.error(), QString("permission-denied"));
        QVERIFY(page.active() && !page.busy());
        QVERIFY(network->restored.isEmpty());
        network->rejection.clear();
        page.stop();
        QTRY_VERIFY(!page.active() && !page.busy());
        QCOMPARE(network->restored, home);
    }

    void staleStopDoesNotReplaceNewConnection()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        network->associate(hotspot, 2);
        QTRY_VERIFY(page.active());
        network->associate(station, 2);
        page.stop();
        QTRY_VERIFY(!page.active() && !page.busy());
        QVERIFY(network->stopped.isEmpty() && network->restored.isEmpty());
    }

    void unresponsiveManagerReleasesBusy()
    {
        WifiHotspot page;
        page.setMonitoring(true);
        QTRY_VERIFY(page.available());
        network->stall = true;
        page.start("A", "testpass");
        QTRY_VERIFY(!network->request.isEmpty());
        QTRY_COMPARE_WITH_TIMEOUT(page.error(), QString("timeout"), 35000);
        QVERIFY(!page.busy() && !page.active());
        QVERIFY(network->stopped.isEmpty());
        // A D-Bus timeout does not cancel the method on the daemon.
        network->associate(hotspot, 2);
        QTRY_VERIFY(page.active());
        page.stop();
        QTRY_VERIFY(!page.active() && !page.busy());
        QCOMPARE(network->stopped, hotspot);
        QCOMPARE(network->restored, home);
    }
};

QTEST_GUILESS_MAIN(WifiHotspotTest)
#include "wifi_hotspot_test.moc"

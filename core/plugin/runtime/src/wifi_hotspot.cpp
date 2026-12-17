#include "wifi_hotspot.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusServiceWatcher>
#include <QPointer>
#include <QTimer>
#include <QUuid>
#include <algorithm>

namespace {
using Path = QDBusObjectPath;
using Settings = QMap<QString, QVariantMap>;
using Objects = QMap<Path, Settings>;
const QString nm = "org.freedesktop.NetworkManager";
const QString root = "/org/freedesktop/NetworkManager";
const QString manager = "org.freedesktop.DBus.ObjectManager";
const QString properties = "org.freedesktop.DBus.Properties";
const QString deviceType = nm + ".Device";
const QString wifiType = deviceType + ".Wireless";
const QString activeType = nm + ".Connection.Active";
const QString wireless = "802-11-wireless";
const QString ethernet = "802-3-ethernet";
constexpr uint apRsnCcmp = 0x40 | 0x20 | 0x08;
constexpr uint frequencyValid = 0x100;
constexpr uint frequency2GHz = 0x200;
constexpr uint frequency5GHz = 0x400;
constexpr int operationTimeout = 25000;

QString diagnostic(const QDBusMessage &reply, const QString &failure)
{
    const QString name = reply.errorName();
    if (name.endsWith(".PermissionDenied") || name.endsWith(".AccessDenied") ||
        name.endsWith(".NotAuthorized") || name.endsWith(".InteractiveAuthorizationRequired"))
        return "permission-denied";
    if (name.endsWith(".NoReply") || name.endsWith(".Timeout") || name.endsWith(".TimedOut"))
        return "timeout";
    if (name.endsWith(".ServiceUnknown") || name.endsWith(".NameHasNoOwner"))
        return "unavailable";
    // Never expose arbitrary daemon text: it can contain submitted values.
    return failure;
}

struct Config {
    QString security = "wpa-psk";
    QString band;
    bool hidden = false;
    QString upstream = "auto";

    bool parse(const QVariantMap &options)
    {
        for (auto it = options.cbegin(); it != options.cend(); ++it) {
            if (it.key() == "hidden") {
                if (it.value().typeId() != QMetaType::Bool)
                    return false;
                hidden = it.value().toBool();
                continue;
            }
            if (it.value().typeId() != QMetaType::QString)
                return false;
            const auto value = it.value().toString();
            if (it.key() == "security" && (value == "wpa-psk" || value == "sae"))
                security = value;
            else if (it.key() == "band" && (value.isEmpty() || value == "bg" || value == "a"))
                band = value;
            else if (it.key() == "upstream" && (value == "auto" || value == "wired" || value == "wifi"))
                upstream = value;
            else
                return false;
        }
        return true;
    }
};

Settings settings(const QString &uuid, const QString &name, const QString &key, const QString &interface,
                  const Config &config)
{
    Settings profile{{"connection",
                      {{"id", "Clavis Hotspot"},
                       {"uuid", uuid},
                       {"type", wireless},
                       {"interface-name", interface},
                       {"autoconnect", false}}},
                     {wireless, {{"mode", "ap"}, {"ssid", name.toUtf8()}, {"hidden", config.hidden}}},
                     {wireless + "-security",
                      {{"key-mgmt", config.security},
                       {"proto", QStringList{"rsn"}},
                       {"pairwise", QStringList{"ccmp"}},
                       {"group", QStringList{"ccmp"}},
                       {"psk-flags", 2u},
                       {"psk", key}}},
                     {"ipv4", {{"method", "shared"}, {"may-fail", false}}},
                     {"ipv6", {{"method", "disabled"}}}};
    if (!config.band.isEmpty())
        profile[wireless]["band"] = config.band;
    if (config.security == "sae")
        profile[wireless + "-security"]["pmf"] = 3; // NM_SETTING_WIRELESS_SECURITY_PMF_REQUIRED
    return profile;
}

struct Device {
    Path path;
    QString interface;
    uint state = 0;
    Path active;
    Path profile;
    uint mode = 0;
    uint capabilities = 0;
    bool capable = false;

    bool supportsBand(const QString &band) const
    {
        return band.isEmpty() || !(capabilities & frequencyValid) ||
               (capabilities & (band == "bg" ? frequency2GHz : frequency5GHz));
    }

    bool idle() const { return state == 30 && active == Path("/"); }
    bool station() const
    {
        return state == 100 && mode == 2 && !profile.path().isEmpty() && profile != Path("/");
    }
    bool usable() const { return capable && (idle() || station()); }
};

Device selectDevice(const Objects &objects, const Path &preferred)
{
    const auto radio = objects.value(Path(root)).value(nm);
    const bool enabled = radio.value("NetworkingEnabled").toBool() &&
                         radio.value("WirelessEnabled").toBool() &&
                         radio.value("WirelessHardwareEnabled").toBool();
    Device candidate;
    for (auto it = objects.cbegin(); it != objects.cend(); ++it) {
        const auto wifi = it.value().value(wifiType);
        if (wifi.isEmpty())
            continue;
        const auto dev = it.value().value(deviceType);
        Device d;
        d.path = it.key();
        d.interface = dev.value("Interface").toString();
        d.state = dev.value("State").toUInt();
        d.active = dev.value("ActiveConnection").value<Path>();
        d.mode = wifi.value("Mode").toUInt();
        const auto active = objects.value(d.active).value(activeType);
        if (active.value("Type") == wireless && active.value("State").toUInt() == 2)
            d.profile = active.value("Connection").value<Path>();
        d.capabilities = wifi.value("WirelessCapabilities").toUInt();
        d.capable = enabled && dev.value("Managed").toBool() && !d.interface.isEmpty() &&
                    (d.capabilities & apRsnCcmp) == apRsnCcmp;
        if (d.path == preferred)
            return d;
        if (d.usable() && (!candidate.usable() || d.idle()))
            candidate = d;
    }
    return candidate;
}

// shared follows system routing. This guard observes NM's IPv4 default; it is not an egress rule.
struct Upstream {
    Path active;
    Path device;
    QString uuid;
    QString type;
};

Upstream defaultUpstream(const Objects &objects)
{
    Upstream result;
    for (auto it = objects.cbegin(); it != objects.cend(); ++it) {
        const auto connection = it.value().value(activeType);
        if (!connection.value("Default").toBool() || connection.value("State").toUInt() != 2)
            continue;
        const auto type = connection.value("Type").toString();
        const auto devices = qdbus_cast<QList<Path>>(connection.value("Devices"));
        const auto uuid = connection.value("Uuid").toString();
        if (!result.type.isEmpty() || devices.size() != 1 || uuid.isEmpty() ||
            (type != wireless && type != ethernet) || connection.value("Vpn").toBool())
            return {};
        const auto interfaces = objects.value(devices.first());
        const auto dev = interfaces.value(deviceType);
        const bool wifi = type == wireless;
        if (dev.value("ActiveConnection").value<Path>() != it.key() || dev.value("State").toUInt() != 100 ||
            dev.value("DeviceType").toUInt() != (wifi ? 2u : 1u) ||
            (wifi && interfaces.value(wifiType).value("Mode").toUInt() != 2))
            return {};
        result = {it.key(), devices.first(), uuid, type};
    }
    return result;
}

// Only the volatile connection we created, never an AP identified by its display name.
struct Lease {
    QString owner;
    Path device;
    Path previous;
    QString uuid;
    QString ssid;
    Path profile;
    Path active;
    Upstream upstream;
    bool upstreamStopRequested = false;

    bool lostUpstream(const Objects &objects) const
    {
        if (upstream.type.isEmpty())
            return false;
        const auto current = defaultUpstream(objects);
        return current.active != upstream.active || current.device != upstream.device ||
               current.uuid != upstream.uuid || current.type != upstream.type;
    }
};
} // namespace

// One in-memory lease per shell. QML pages can disappear during authorization or activation.
class HotspotSession : public QObject {
    Q_OBJECT
  public:
    static HotspotSession *instance()
    {
        static QPointer<HotspotSession> session;
        if (!session)
            session = new HotspotSession;
        return session;
    }

    bool available = false;
    bool active = false;
    QString interfaceName;
    QString error;
    QString ssid() const { return active ? lease.ssid : QString{}; }
    bool busy() const { return phase != Idle; }

    void monitor(bool enabled)
    {
        monitors += enabled ? 1 : -1;
        if (enabled && monitors == 1 && !busy()) {
            if (lease.uuid.isEmpty())
                error.clear();
            watch();
            refresh();
        } else if (!enabled) {
            watch();
        }
    }

    void start(const QString &name, const QString &key, const QVariantMap &options)
    {
        if (busy() || active)
            return;
        if (name.isEmpty() || !name.isValidUtf16() || name.toUtf8().size() > 32)
            return finish("invalid-ssid");
        if (key.size() < 8 || key.size() > 63 || !std::all_of(key.cbegin(), key.cend(), [](QChar c) {
                return c.unicode() >= 0x20 && c.unicode() <= 0x7e;
            }))
            return finish("invalid-password");
        Config config;
        if (!config.parse(options))
            return finish("invalid-options");
        if (!available)
            return finish("unavailable");
        begin(PrepareStart);
        snapshot([this, name, key, config](const Objects &objects, const QString &owner) {
            const Device target = selectDevice(objects, selected.path);
            if (owner != selectedOwner || !target.usable() || target.path != selected.path ||
                target.active != selected.active || target.profile != selected.profile)
                return finish("unavailable");
            Upstream upstream;
            if (config.upstream != "auto") {
                upstream = defaultUpstream(objects);
                if (upstream.type != (config.upstream == "wifi" ? wireless : ethernet))
                    return finish("upstream-unavailable");
                if (config.upstream == "wifi" && (!target.idle() || target.path == upstream.device))
                    return finish("wifi-interface-required");
            }
            if (!target.supportsBand(config.band))
                return finish("unsupported-band");
            lease = {
                owner, target.path, target.profile, QUuid::createUuid().toString(QUuid::WithoutBraces), name,
                {},    {},          upstream};
            const auto profile = settings(lease.uuid, name, key, target.interface, config);
            const QVariantMap activation{{"persist", "volatile"}, {"bind-activation", "dbus-client"}};
            auto request = method("AddAndActivateConnection2");
            request << QVariant::fromValue(profile) << target.path << Path("/") << activation;
            send(request, operationTimeout, [this](const QDBusMessage &reply) {
                if (reply.type() != QDBusMessage::ReplyMessage || reply.signature() != "ooa{sv}") {
                    const auto reason = diagnostic(reply, "activation-failed");
                    if (reason != "timeout")
                        lease = {};
                    return finish(reason);
                }
                const auto args = reply.arguments();
                lease.profile = args.at(0).value<Path>();
                lease.active = args.at(1).value<Path>();
                waitFor(Starting);
            });
        });
    }

    void stop()
    {
        if (busy() || !active)
            return;
        begin(PrepareStop);
        refresh();
    }

  signals:
    void changed();

  private:
    enum Phase { Idle, PrepareStart, Starting, PrepareStop, Stopping, Restoring };
    Phase phase = Idle;
    Lease lease;
    Device selected;
    QString selectedOwner;
    Path reconnect;
    QString failure;
    int monitors = 0;
    bool watching = false;
    bool pending = false;
    bool dirty = false;
    quint64 generation = 0;
    QDBusConnection bus = QDBusConnection::systemBus();
    QDBusServiceWatcher service;
    QTimer deadline;
    QTimer coalesce;

    HotspotSession() : QObject(QCoreApplication::instance())
    {
        qDBusRegisterMetaType<Settings>();
        qDBusRegisterMetaType<Objects>();
        service.setConnection(bus);
        connect(&service, &QDBusServiceWatcher::serviceOwnerChanged, this, [this] {
            lease = {};
            available = active = false;
            interfaceName.clear();
            finish("unavailable");
            refresh();
        });
        coalesce.setSingleShot(true);
        coalesce.setInterval(40);
        connect(&coalesce, &QTimer::timeout, this, &HotspotSession::refresh);
        deadline.setSingleShot(true);
        connect(&deadline, &QTimer::timeout, this, [this] {
            if (phase == Starting) {
                failure = "timeout";
                phase = PrepareStop;
                cancelPending();
                refresh();
            } else {
                finish("timeout");
            }
        });
    }

    void watch()
    {
        const bool needed = monitors > 0 || busy() || !lease.uuid.isEmpty();
        if (needed == watching)
            return;
        watching = needed;
        if (needed) {
            service.setWatchedServices({nm});
            bus.connect(nm, {}, properties, "PropertiesChanged", this, SLOT(propertiesChanged(QString)));
            bus.connect(nm, "/org/freedesktop", manager, "InterfacesAdded", this, SLOT(schedule()));
            bus.connect(nm, "/org/freedesktop", manager, "InterfacesRemoved", this, SLOT(schedule()));
        } else {
            service.setWatchedServices({});
            bus.disconnect(nm, {}, properties, "PropertiesChanged", this, SLOT(propertiesChanged(QString)));
            bus.disconnect(nm, "/org/freedesktop", manager, "InterfacesAdded", this, SLOT(schedule()));
            bus.disconnect(nm, "/org/freedesktop", manager, "InterfacesRemoved", this, SLOT(schedule()));
            cancelPending();
            available = active = false;
            interfaceName.clear();
        }
    }

  private slots:
    void propertiesChanged(const QString &type)
    {
        if (type == nm || type == deviceType || type == wifiType || type == activeType)
            schedule();
    }

    void schedule()
    {
        if (watching && !coalesce.isActive())
            coalesce.start();
    }

  private:
    void cancelPending()
    {
        ++generation;
        pending = dirty = false;
        coalesce.stop();
    }

    void begin(Phase next)
    {
        cancelPending();
        phase = next;
        error.clear();
        failure.clear();
        watch();
        emit changed();
    }

    void finish(const QString &reason = {})
    {
        // A signal can arrive before a method reply (including a timeout).
        const bool rescan = dirty || coalesce.isActive();
        deadline.stop();
        cancelPending();
        phase = Idle;
        error = reason;
        watch();
        if (rescan)
            schedule();
        emit changed();
    }

    void waitFor(Phase next)
    {
        phase = next;
        deadline.start(operationTimeout);
        refresh();
    }

    QDBusMessage method(const QString &name) const
    {
        auto message = QDBusMessage::createMethodCall(lease.owner, root, nm, name);
        message.setInteractiveAuthorizationAllowed(true);
        return message;
    }

    template <typename Callback> void send(const QDBusMessage &request, int timeout, Callback callback)
    {
        pending = true;
        const auto id = ++generation;
        auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(request, timeout), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id, callback] {
            watcher->deleteLater();
            if (id != generation)
                return;
            pending = false;
            callback(watcher->reply());
            if (dirty && !pending)
                schedule();
        });
    }

    template <typename Callback> void snapshot(Callback callback)
    {
        // QDBusMessage::service() is empty for replies. Resolve the unique owner
        // first and pin the snapshot and all subsequent actions to that peer.
        auto lookup = QDBusMessage::createMethodCall("org.freedesktop.DBus", "/org/freedesktop/DBus",
                                                     "org.freedesktop.DBus", "GetNameOwner");
        lookup << nm;
        dirty = false;
        send(lookup, 5000, [this, callback](const QDBusMessage &result) {
            const auto owner = result.arguments().value(0).toString();
            if (result.type() != QDBusMessage::ReplyMessage || result.signature() != "s" ||
                !owner.startsWith(':'))
                return snapshotFailed(result);
            auto request =
                QDBusMessage::createMethodCall(owner, "/org/freedesktop", manager, "GetManagedObjects");
            send(request, 5000, [this, callback, owner](const QDBusMessage &reply) {
                if (reply.type() != QDBusMessage::ReplyMessage || reply.signature() != "a{oa{sa{sv}}}")
                    return snapshotFailed(reply);
                const auto objects = qdbus_cast<Objects>(reply.arguments().first());
                if (!objects.value(Path(root)).contains(nm))
                    return snapshotFailed(reply);
                callback(objects, owner);
            });
        });
    }

    void snapshotFailed(const QDBusMessage &reply)
    {
        available = active = false;
        interfaceName.clear();
        finish(diagnostic(reply, "network-manager-error"));
    }

    void refresh()
    {
        if (!watching)
            return;
        if (pending) {
            dirty = true;
            return;
        }
        snapshot([this](const Objects &objects, const QString &owner) { update(objects, owner); });
    }

    void update(const Objects &objects, const QString &owner)
    {
        if (!lease.owner.isEmpty() && owner != lease.owner) {
            lease = {};
            if (busy())
                return finish("unavailable");
        }
        auto d = selectDevice(objects, lease.device);
        // A timed-out call may have reached NM. Recover only the UUID generated for that call.
        if (!lease.uuid.isEmpty() && lease.active.path().isEmpty() && d.path == lease.device) {
            const auto current = objects.value(d.active).value(activeType);
            if (current.value("Uuid") == lease.uuid) {
                lease.active = d.active;
                lease.profile = current.value("Connection").value<Path>();
            }
        }
        const auto connection = objects.value(lease.active).value(activeType);
        const bool ours = !lease.uuid.isEmpty() && d.path == lease.device &&
                          connection.value("Uuid") == lease.uuid &&
                          connection.value("Connection").value<Path>() == lease.profile &&
                          connection.value("Type") == wireless;
        const uint state = ours ? connection.value("State").toUInt() : 0;
        active = ours && d.active == lease.active && state == 2 && d.mode == 3;
        if ((phase == Idle || phase == PrepareStop) && !ours && !lease.active.path().isEmpty() &&
            !(phase == PrepareStop && failure == "timeout")) {
            lease = {};
            d = selectDevice(objects, {});
        }
        selected = d;
        selectedOwner = owner;
        available = active || d.usable();
        interfaceName = d.interface;
        if ((phase == Idle || phase == Starting) && ours && d.active == lease.active &&
            (state == 1 || state == 2) && !lease.upstreamStopRequested && lease.lostUpstream(objects)) {
            // Revalidate ownership before stopping; never loop on denied authorization.
            deadline.stop();
            begin(PrepareStop);
            failure = "upstream-changed";
            refresh();
            return;
        }
        if (phase == Idle) {
            watch();
            if (error == "unavailable" || error == "network-manager-error")
                error.clear();
            emit changed();
            return;
        }
        if (phase == PrepareStop) {
            if (active || (!failure.isEmpty() && ours && d.active == lease.active && state == 1)) {
                if (failure == "upstream-changed")
                    lease.upstreamStopRequested = true;
                return deactivate();
            }
            if (failure == "timeout" && d.path == lease.device && d.idle() && d.capable &&
                !lease.previous.path().isEmpty())
                return restore(objects);
            return finish(failure.isEmpty() ? QString("stop-failed") : failure);
        }
        if (phase == Starting) {
            if (active)
                return finish();
            if (ours && state > 0 && state < 4)
                return;
            failure = "activation-failed";
        }
        if (phase == Restoring) {
            const auto restored = objects.value(reconnect).value(activeType);
            if (d.active == reconnect && d.profile == lease.previous) {
                lease = {};
                return finish(failure);
            }
            if (restored.value("State").toUInt() == 1)
                return;
            lease = {};
            return finish("restore-failed");
        }
        if (phase == Stopping && ours && state != 4)
            return;
        if (d.path == lease.device && (d.state == 110 || d.state == 120 || d.active == lease.active))
            return;
        if (d.path == lease.device && d.idle() && d.capable && !lease.previous.path().isEmpty())
            return restore(objects);
        lease = {};
        finish(failure);
    }

    void deactivate()
    {
        auto request = method("DeactivateConnection");
        request << lease.active;
        send(request, operationTimeout, [this](const QDBusMessage &reply) {
            if (reply.type() != QDBusMessage::ReplyMessage || !reply.signature().isEmpty())
                return finish(diagnostic(reply, "stop-failed"));
            waitFor(Stopping);
        });
    }

    void restore(const Objects &objects)
    {
        deadline.stop();
        if (!objects.value(lease.previous).contains(nm + ".Settings.Connection")) {
            lease = {};
            return finish("restore-failed");
        }
        auto request = method("ActivateConnection");
        request << lease.previous << lease.device << Path("/");
        send(request, operationTimeout, [this](const QDBusMessage &reply) {
            if (reply.type() != QDBusMessage::ReplyMessage || reply.signature() != "o") {
                lease = {};
                return finish(diagnostic(reply, "restore-failed"));
            }
            reconnect = reply.arguments().first().value<Path>();
            waitFor(Restoring);
        });
    }
};

WifiHotspot::WifiHotspot(QObject *parent) : QObject(parent), m_session(HotspotSession::instance())
{
    connect(m_session, &HotspotSession::changed, this, &WifiHotspot::changed);
}

WifiHotspot::~WifiHotspot()
{
    if (m_monitoring)
        m_session->monitor(false);
}

void WifiHotspot::setMonitoring(bool enabled)
{
    if (enabled == m_monitoring)
        return;
    m_monitoring = enabled;
    m_session->monitor(enabled);
    emit monitoringChanged();
    emit changed();
}

bool WifiHotspot::available() const { return m_session->available; }
bool WifiHotspot::active() const { return m_session->active; }
bool WifiHotspot::busy() const { return m_session->busy(); }
QString WifiHotspot::ssid() const { return m_session->ssid(); }
QString WifiHotspot::error() const { return m_session->error; }
QString WifiHotspot::interfaceName() const { return m_session->interfaceName; }
void WifiHotspot::start(const QString &ssid, const QString &password) { startConfigured(ssid, password, {}); }
void WifiHotspot::startConfigured(const QString &ssid, const QString &password, const QVariantMap &options)
{
    m_session->start(ssid, password, options);
}
void WifiHotspot::stop() { m_session->stop(); }

#include "wifi_hotspot.moc"

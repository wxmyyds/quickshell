#include "wired_devices.h"
#include "runtime/udev_monitor.h"

#include <cerrno>
#include <cstring>
#include <libudev.h>
#include <memory>

namespace {
using Node = WiredDeviceSource::Node;
using Snapshot = WiredDeviceSource::Snapshot;

QString iconFor(const Node &node, const QString &name)
{
    const auto interfaces = node.value("ID_USB_INTERFACES");
    if (interfaces.contains(":08"))
        return "hard_drive";
    if (interfaces.contains(":030101:"))
        return "keyboard";
    if (interfaces.contains(":030102:"))
        return "mouse";
    if (name.contains("gamepad", Qt::CaseInsensitive) || name.contains("joystick", Qt::CaseInsensitive) ||
        name.contains("game controller", Qt::CaseInsensitive))
        return "sports_esports";
    return "usb";
}

QString label(const Node &node, const char *attribute, const char *property, const char *database)
{
    const auto text = node.value(attribute).simplified();
    if (!text.isEmpty())
        return text;
    const auto model = node.value(database).simplified();
    if (!model.isEmpty())
        return model;
    return node.value(property).replace('_', ' ').simplified();
}

QVariantList deviceRows(const Snapshot &nodes)
{
    QVariantList rows;
    for (const auto &node : nodes) {
        if (node.value("DEVTYPE") != "usb_device" || node.value("devpath") == "0" ||
            node.value("removable") == "fixed" || node.value("ID_INTEGRATION") == "internal")
            continue;
        auto name = label(node, "product", "ID_MODEL", "ID_MODEL_FROM_DATABASE");
        if (name.isEmpty() && !node.value("idVendor").isEmpty() && !node.value("idProduct").isEmpty())
            name = node.value("idVendor") + ':' + node.value("idProduct");
        if (name.isEmpty())
            continue;
        const auto vendor = label(node, "manufacturer", "ID_VENDOR", "ID_VENDOR_FROM_DATABASE");
        rows.append(QVariantMap{{"name", name}, {"vendor", vendor}, {"icon", iconFor(node, name)}});
    }
    return rows;
}

int readNode(udev_device *device, Node &node)
{
    const auto copy = [&](const char *key, auto getter) {
        errno = 0;
        if (const auto *value = getter(device, key))
            node.insert(key, QString::fromUtf8(value));
        else if (errno == EACCES || errno == EPERM)
            return errno;
        return 0;
    };
    for (const auto *key : {"DEVTYPE", "ID_INTEGRATION", "ID_USB_INTERFACES", "ID_MODEL", "ID_VENDOR",
                            "ID_MODEL_FROM_DATABASE", "ID_VENDOR_FROM_DATABASE"}) {
        if (const int error = copy(key, udev_device_get_property_value))
            return error;
    }
    for (const auto *key : {"devpath", "removable", "product", "manufacturer", "idVendor", "idProduct"}) {
        if (const int error = copy(key, udev_device_get_sysattr_value))
            return error;
    }
    return 0;
}

int enumerateUsb(Snapshot &nodes)
{
    using Scan = std::unique_ptr<udev_enumerate, decltype(&udev_enumerate_unref)>;
    using Device = std::unique_ptr<udev_device, decltype(&udev_device_unref)>;
    errno = 0;
    std::unique_ptr<udev, decltype(&udev_unref)> context(udev_new(), udev_unref);
    if (!context)
        return errno ? errno : ENOMEM;
    Scan scan(udev_enumerate_new(context.get()), udev_enumerate_unref);
    if (!scan)
        return errno ? errno : ENOMEM;
    int result = udev_enumerate_add_match_subsystem(scan.get(), "usb");
    if (result < 0)
        return -result;
    result = udev_enumerate_scan_devices(scan.get());
    if (result < 0)
        return -result;

    udev_list_entry *entry;
    udev_list_entry_foreach(entry, udev_enumerate_get_list_entry(scan.get()))
    {
        const auto *path = udev_list_entry_get_name(entry);
        errno = 0;
        Device device(udev_device_new_from_syspath(context.get(), path), udev_device_unref);
        if (!device) {
            if (errno == ENOENT || errno == ENODEV)
                continue; // Unplugged between the scan and the lookup.
            return errno ? errno : EIO;
        }
        Node node;
        if (const int error = readNode(device.get(), node))
            return error;
        nodes.append(std::move(node));
    }
    return 0;
}

class UsbSource : public WiredDeviceSource {
  public:
    void setActive(bool active) override
    {
        if (!active) {
            m_monitor.reset();
            return;
        }
        // Subscribe first so a change during the initial scan cannot be lost.
        errno = 0;
        m_monitor = std::make_unique<UdevMonitor>("usb");
        if (!m_monitor->active()) {
            const int error = errno ? errno : EIO;
            m_monitor.reset();
            emit snapshotReady({}, error);
            return;
        }
        connect(m_monitor.get(), &UdevMonitor::changed, this, &UsbSource::refresh, Qt::QueuedConnection);
        refresh();
    }

  private:
    void refresh()
    {
        if (!m_monitor)
            return;
        Snapshot nodes;
        const int error = enumerateUsb(nodes);
        emit snapshotReady(nodes, error);
    }

    std::unique_ptr<UdevMonitor> m_monitor;
};
} // namespace

WiredDevices::WiredDevices(QObject *parent) : WiredDevices(*new UsbSource, parent)
{
    m_source.setParent(this);
}

WiredDevices::WiredDevices(WiredDeviceSource &source, QObject *parent) : QObject(parent), m_source(source)
{
    connect(&source, &WiredDeviceSource::snapshotReady, this, [this](const Snapshot &nodes, int error) {
        if (m_active)
            publish(nodes, error);
    });
}

WiredDevices::~WiredDevices()
{
    if (m_active) {
        m_active = false;
        m_source.setActive(false);
    }
}

void WiredDevices::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    m_source.setActive(active);
    if (!active)
        publish({}, 0);
    emit activeChanged();
}

void WiredDevices::publish(const Snapshot &nodes, int error)
{
    QString diagnostic;
    if (error) {
        QString code = QString::number(error);
        if (error == EACCES)
            code = QStringLiteral("EACCES");
        else if (error == EPERM)
            code = QStringLiteral("EPERM");
        const auto reason = QString::fromLocal8Bit(std::strerror(error));
        diagnostic = QStringLiteral("USB discovery failed (%1): %2").arg(code, reason);
    }
    const auto rows = error ? QVariantList{} : deviceRows(nodes);
    const bool rowsChanged = rows != m_devices;
    const bool diagnosticChanged = diagnostic != m_error;
    m_devices = rows;
    m_error = diagnostic;
    if (rowsChanged)
        emit devicesChanged();
    if (diagnosticChanged)
        emit errorChanged();
}

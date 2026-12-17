#include "wired_devices.h"

#include <QSignalSpy>
#include <QTest>
#include <cerrno>

namespace {
using Node = QMap<QString, QString>;

// Uppercase keys are udev properties; lowercase keys are USB sysfs attributes.
Node peripheral(const QString &port, const QString &product, const QString &interfaces)
{
    return {{"DEVTYPE", "usb_device"},
            {"DEVPATH", "/devices/pci0000:00/usb1/1-" + port},
            {"devpath", port},
            {"product", product},
            {"ID_USB_INTERFACES", interfaces}};
}

class OfflineUsb : public WiredDeviceSource {
  public:
    void setActive(bool active) override
    {
        listening = active;
        if (listening)
            emit snapshotReady(nodes, error);
    }

    bool listening = false;
    QList<Node> nodes;
    int error = 0;
};
} // namespace

class WiredDevicesTest : public QObject {
    Q_OBJECT

  private slots:
    void excludesInfrastructureAndIntegratedDevicesByMarker()
    {
        OfflineUsb usb;
        Node rootHub{{"DEVTYPE", "usb_device"},
                     {"DEVPATH", "/devices/pci0000:00/usb1"},
                     {"devpath", "0"},
                     {"product", "xHCI Host Controller"}};
        auto fixed = peripheral("1", "Bluetooth Adapter", ":e00101:");
        fixed["removable"] = "fixed";
        auto integrated = peripheral("2", "Camera", ":0e0100:");
        integrated["ID_INTEGRATION"] = "internal";
        auto external = peripheral("3", "Bluetooth Adapter", ":e00101:");
        external["removable"] = "removable";
        external["manufacturer"] = "External";
        usb.nodes = {rootHub, fixed, integrated, external};

        WiredDevices page(usb);
        page.setActive(true);
        QCOMPARE(page.devices().size(), 1);
        QCOMPARE(page.devices().first().toMap().value("name").toString(), QString("Bluetooth Adapter"));
        QCOMPARE(page.devices().first().toMap().value("vendor").toString(), QString("External"));
    }

    void countsPhysicalDevicesNotInterfacesOrModelNames()
    {
        OfflineUsb usb;
        const auto receiver = peripheral("2", "Combo Receiver", ":030101:030102:");
        auto keyboard = receiver;
        keyboard["DEVTYPE"] = "usb_interface";
        keyboard["DEVPATH"] += "/1-2:1.0";
        auto mouse = keyboard;
        mouse["DEVPATH"] = receiver.value("DEVPATH") + "/1-2:1.1";
        usb.nodes = {keyboard, receiver, mouse, peripheral("4", "Combo Receiver", ":030101:030102:")};

        WiredDevices page(usb);
        page.setActive(true);
        const auto devices = page.devices();
        QCOMPARE(devices.size(), 2);
        for (const auto &device : devices)
            QCOMPARE(device.toMap().value("name").toString(), QString("Combo Receiver"));
    }

    void showsProductNotSerialOrGenericDatabaseLabel()
    {
        OfflineUsb usb;
        auto drive = peripheral("3.2", "Pocket SSD", ":080650:");
        drive["manufacturer"] = "Example";
        drive["ID_MODEL_FROM_DATABASE"] = "Mass Storage Device";
        drive["ID_SERIAL"] = "Example_Pocket_SSD_PRIVATE123";
        drive["ID_SERIAL_SHORT"] = "PRIVATE123";
        drive["serial"] = "PRIVATE123";
        usb.nodes = {drive};

        WiredDevices page(usb);
        page.setActive(true);
        QCOMPARE(page.devices().size(), 1);
        const auto row = page.devices().first().toMap();
        QCOMPARE(row.value("name").toString(), QString("Pocket SSD"));
        QCOMPARE(row.value("vendor").toString(), QString("Example"));
        QCOMPARE(row.value("icon").toString(), QString("hard_drive"));
        for (const auto &value : row)
            QVERIFY(!value.toString().contains("PRIVATE123"));
    }

    void followsHotplugOnlyWhileActive()
    {
        OfflineUsb usb;
        usb.nodes = {peripheral("1", "Keyboard", ":030101:")};
        {
            WiredDevices page(usb);
            QVERIFY(!page.active());
            QVERIFY(!usb.listening);
            QVERIFY(page.devices().isEmpty());
            QVERIFY(page.error().isEmpty());

            page.setActive(true);
            QVERIFY(page.active());
            QVERIFY(usb.listening);
            QCOMPARE(page.devices().size(), 1);
            QCOMPARE(page.devices().first().toMap().value("icon").toString(), QString("keyboard"));
            QSignalSpy changes(&page, &WiredDevices::devicesChanged);
            page.setActive(true);
            emit usb.snapshotReady(usb.nodes, 0);
            QCOMPARE(changes.size(), 0);
            usb.nodes.append(peripheral("2", "Mouse", ":030102:"));
            emit usb.snapshotReady(usb.nodes, 0);
            QCOMPARE(changes.size(), 1);
            QCOMPARE(page.devices().size(), 2);
            usb.nodes.removeFirst();
            emit usb.snapshotReady(usb.nodes, 0);
            QCOMPARE(page.devices().size(), 1);
            QCOMPARE(page.devices().first().toMap().value("icon").toString(), QString("mouse"));
            usb.nodes.clear();
            emit usb.snapshotReady(usb.nodes, 0);
            QVERIFY(page.devices().isEmpty());
            QVERIFY(page.error().isEmpty());

            page.setActive(false);
            QVERIFY(!usb.listening);
            usb.nodes = {peripheral("3", "Gamepad", ":030000:")};
            emit usb.snapshotReady(usb.nodes, 0);
            QVERIFY(page.devices().isEmpty());
            page.setActive(true);
            QCOMPARE(page.devices().size(), 1);
            const auto row = page.devices().first().toMap();
            QCOMPARE(row.value("name").toString(), QString("Gamepad"));
            QCOMPARE(row.value("vendor").typeId(), QMetaType::QString);
            QCOMPARE(row.value("icon").toString(), QString("sports_esports"));
        }
        QVERIFY(!usb.listening);
    }

    void permissionFailureIsNotAnEmptySuccess()
    {
        OfflineUsb usb;
        usb.nodes = {peripheral("1", "Mouse", ":030102:")};
        WiredDevices page(usb);
        page.setActive(true);
        QCOMPARE(page.devices().size(), 1);
        emit usb.snapshotReady(usb.nodes, EACCES);
        QVERIFY(page.error().contains("EACCES"));
        QVERIFY(page.devices().isEmpty());

        page.setActive(false);
        usb.error = EPERM;
        page.setActive(true);
        QVERIFY(page.error().contains("EPERM"));
        QVERIFY(page.devices().isEmpty());

        usb.nodes.clear();
        emit usb.snapshotReady(usb.nodes, 0);
        QVERIFY(page.error().isEmpty());
        QVERIFY(page.devices().isEmpty());
    }
};

QTEST_GUILESS_MAIN(WiredDevicesTest)
#include "wired_devices_test.moc"

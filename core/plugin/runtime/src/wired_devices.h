#pragma once

#include <QMap>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// One full snapshot of USB nodes per change. Errors are positive errno values.
class WiredDeviceSource : public QObject {
    Q_OBJECT
  public:
    using QObject::QObject;
    using Node = QMap<QString, QString>;
    using Snapshot = QList<Node>;
    virtual void setActive(bool active) = 0;

  signals:
    void snapshotReady(const Snapshot &nodes, int error);
};

class WiredDevices : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

  public:
    explicit WiredDevices(QObject *parent = nullptr);
    // An injected source belongs to the caller and must outlive this instance.
    explicit WiredDevices(WiredDeviceSource &source, QObject *parent = nullptr);
    ~WiredDevices() override;
    bool active() const { return m_active; }
    void setActive(bool active);
    QVariantList devices() const { return m_devices; }
    QString error() const { return m_error; }

  signals:
    void activeChanged();
    void devicesChanged();
    void errorChanged();

  private:
    void publish(const WiredDeviceSource::Snapshot &nodes, int error);

    WiredDeviceSource &m_source;
    bool m_active = false;
    QVariantList m_devices;
    QString m_error;
};

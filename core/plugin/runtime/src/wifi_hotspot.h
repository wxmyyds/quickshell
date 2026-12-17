#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class HotspotSession;

class WifiHotspot : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool monitoring READ monitoring WRITE setMonitoring NOTIFY monitoringChanged)
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(bool active READ active NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString ssid READ ssid NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString interfaceName READ interfaceName NOTIFY changed)

  public:
    explicit WifiHotspot(QObject *parent = nullptr);
    ~WifiHotspot() override;
    bool monitoring() const { return m_monitoring; }
    void setMonitoring(bool enabled);
    bool available() const;
    bool active() const;
    bool busy() const;
    QString ssid() const;
    QString error() const;
    QString interfaceName() const;
    Q_INVOKABLE void start(const QString &ssid, const QString &password);
    Q_INVOKABLE void startConfigured(const QString &ssid, const QString &password,
                                     const QVariantMap &options);
    Q_INVOKABLE void stop();

  signals:
    void monitoringChanged();
    void changed();

  private:
    HotspotSession *m_session;
    bool m_monitoring = false;
};

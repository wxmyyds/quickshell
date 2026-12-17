#pragma once

#include <QDir>
#include <QHash>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class InstalledPackages : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(QVariantList packages READ packages NOTIFY packagesChanged)

  public:
    explicit InstalledPackages(QObject *parent = nullptr);
    explicit InstalledPackages(const QDir &root, QObject *parent = nullptr);

    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    QVariantList packages() const { return m_packages; }
    Q_INVOKABLE void refresh();
    Q_INVOKABLE QVariantMap details(const QString &packageName) const;

  signals:
    void loadingChanged();
    void errorChanged();
    void packagesChanged();

  private:
    const QDir m_root;
    bool m_loading = false;
    QString m_error;
    QVariantList m_packages;
    QHash<QString, QVariantMap> m_details;
};

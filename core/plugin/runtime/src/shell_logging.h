#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

class ShellLogging : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)

  public:
    explicit ShellLogging(QObject *parent = nullptr) : QObject(parent) {}
    ~ShellLogging() override;
    bool muted() const { return m_muted; }
    void setMuted(bool muted);

  signals:
    void mutedChanged();

  private:
    bool m_muted = false;
};

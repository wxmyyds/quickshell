#pragma once

#include <QJsonObject>
#include <QStringList>
#include <utility>
#include <unistd.h>

namespace Recording {

enum ExitCode {
    Success,
    Failure,
    Usage,
    Dependency,
    Conflict,
    StateFailure,
    StartFailure,
    StopFailure,
    Postprocess
};

struct Options {
    QString kind, action, output, geometry, source;
    QString type = "video", target = "region", audio = "none";
    int fps = 60;
    bool clipboard = false;
    bool json = false;

    bool sound() const { return kind == "audio"; }
    QString command() const { return kind + '.' + action; }
    QString recorder() const { return sound() ? "ffmpeg" : "gpu-screen-recorder"; }
};

struct Problem {
    ExitCode status;
    QJsonObject error;
    QJsonObject extra;
    Problem(ExitCode status, const QString &code, const QString &message, QJsonObject extra = {},
            QJsonObject details = {});
};

class Fd {
  public:
    explicit Fd(int fd = -1) : m_fd(fd) {}
    ~Fd()
    {
        if (m_fd >= 0)
            ::close(m_fd);
    }
    Fd(const Fd &) = delete;
    Fd(Fd &&other) noexcept : m_fd(std::exchange(other.m_fd, -1)) {}
    Fd &operator=(Fd other) noexcept
    {
        std::swap(m_fd, other.m_fd);
        return *this;
    }
    int get() const { return m_fd; }
    explicit operator bool() const { return m_fd >= 0; }

  private:
    int m_fd;
};

QString systemError();
qint64 now();
QJsonObject idle();
bool active(const QJsonObject &state);
bool respond(const Options &options, QJsonObject state, int status, const QString &event = {});

class Store {
  public:
    explicit Store(const QString &kind);
    Fd lock(bool wait = false) const;
    QJsonObject load() const;
    void save(QJsonObject &state) const;
    QByteArray watchPath() const;
    QByteArray filename() const { return m_kind + ".json"; }

  private:
    QByteArray m_kind;
    Fd m_directory;
};

struct Capture {
    QString program;
    QStringList arguments;
};
Capture prepare(const Options &options, QJsonObject &state);
void finalize(const Options &options, QJsonObject &state);
void discardReservation(const QJsonObject &state);
void copyUri(const QString &output);
void launch(const Options &options, const Store &store, QJsonObject &state, const Capture &capture);
Fd monitor(const Options &options, const QJsonObject &state);
void reconcile(const Options &options, const Store &store, QJsonObject &state);
void pause(const Options &options, const Store &store, QJsonObject &state);
void stop(const Options &options, const Store &store, QJsonObject &state);
int watch(const Options &options, const Store &store);

} // namespace Recording

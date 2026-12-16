#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QList>
#include <QMap>
#include <QSet>
#include <QString>
#include <QStringList>
#include <stdexcept>

namespace Clavis::NiriConfig {
using Object = QJsonObject;
using Array = QJsonArray;
[[noreturn]] inline void fail(const QString &message) { throw std::runtime_error(message.toStdString()); }
struct Node {
    QString name;
    Array args;
    Object props;
    QList<Node> children;
    QString tag;
    qsizetype start = -1, end = -1, childrenEnd = -1;
    QStringList argTags;
    QMap<QString, QString> propTags;
    Node() = default;
    explicit Node(QString name, Array args = {}, Object props = {}, QList<Node> children = {});
};
QList<Node> parse(const QString &text);
QString render(const Node &node);
struct Change {
    qsizetype start, end;
    QString value;
};
QString splice(QString text, QList<Change> changes);
struct Graph {
    QString main;
    QMap<QString, QString> files; // null QString = absent, empty non-null = empty file
    QMap<QString, QList<Node>> documents;
    QSet<QString> references, missing;
    QMap<QString, QString> targets;
    QMap<QPair<QString, qsizetype>, QString> includes;
    QList<QPair<QString, Node>> ordered;
    QString error;
    explicit Graph(const QString &main, const QSet<QString> &repair = {},
                   const QMap<QString, QString> &replacements = {}, bool tolerant = false);
    QString revision() const;
    void unchanged() const;
    void validate(const QString &program = "niri") const;
};
// Only niri's ordinary validation rejection may be reported as a binding diagnostic.
struct Rejected : std::runtime_error {
    using std::runtime_error::runtime_error;
};
QString invokeNiri(const QString &program, const QStringList &arguments, int timeout);
QString readOptional(const QString &path);
inline const QStringList features{
    "effects", "cursor", "layer-rules", "binds", "outputs", "minimize-animation", "hot-corners"};
QString fragmentPath(const QString &main, const QString &feature);
QString mainPath(const Object &request);
QString pathKey(const QString &path);
QString readText(const QString &path);
void safeTarget(const QString &path, bool missing = false);
void replaceFile(const QString &path, const QString &text);
QString identity(const Object &output);
bool matches(const QString &name, const Object &output);
Array inspectOutputs(const Graph &graph, const QString &path);
QString editOutputs(const Graph &graph, const QString &path, const Object &request);
QString initial(const QString &feature, const Object &request);
QPair<Array, QString> bindings(const Graph &graph, const QString &managed);
QString editBindings(const Graph &graph, const QString &path, const Object &request);
Object minimizeAnimationState(const Graph &graph);
QString editMinimizeAnimation(const QString &previous, const Object &request);
Object hotCornersState(const Graph &graph);
QString hotCornersConflictMessage(const Object &state);
QString editHotCorners(const QString &previous);
Object status(const Object &request);
Object mutate(const Object &request, bool *published = nullptr);
Object run(const Object &request);
void restoreOutputPublication(const QString &main, const QString &candidate, const QString &previous);
Object preview(const Object &request);
} // namespace Clavis::NiriConfig

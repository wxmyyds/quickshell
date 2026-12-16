#include "clipboard.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <cerrno>
#include <QJsonArray>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QStringDecoder>
#include <QUrl>
#include <QtEndian>
#include <algorithm>
#include <sys/stat.h>
#include <unistd.h>

namespace Clipboard {
namespace {
struct Image {
    QString mime;
    quint32 width = 0, height = 0;
    bool tooLarge() const { return width > 16384 || height > 16384; }
};

// Header inspection only. In particular do not render markup or re-encode
// animated images; the preview and the restored selection use identical bytes.
Image imageInfo(QByteArrayView data)
{
    const auto *p = reinterpret_cast<const uchar *>(data.data());
    const auto n = data.size();
    if (n >= 24 && data.startsWith("\x89PNG\r\n\x1a\n"))
        return {"image/png", qFromBigEndian<quint32>(p + 16), qFromBigEndian<quint32>(p + 20)};
    if (n >= 10 && (data.startsWith("GIF87a") || data.startsWith("GIF89a")))
        return {"image/gif", qFromLittleEndian<quint16>(p + 6), qFromLittleEndian<quint16>(p + 8)};
    if (n >= 30 && data.startsWith("RIFF") && data.sliced(8, 4) == "WEBP") {
        if (data.sliced(12, 4) == "VP8X") {
            auto size = [](const uchar *v) -> quint32 { return 1 + v[0] + (v[1] << 8) + (v[2] << 16); };
            return {"image/webp", size(p + 24), size(p + 27)};
        }
        if (data.sliced(12, 4) == "VP8 " && data.sliced(23, 3) == "\x9d\x01\x2a")
            return {"image/webp", qFromLittleEndian<quint16>(p + 26) & 0x3fffu,
                    qFromLittleEndian<quint16>(p + 28) & 0x3fffu};
        if (data.sliced(12, 4) == "VP8L" && p[20] == 0x2f) {
            auto bits = qFromLittleEndian<quint32>(p + 21);
            return {"image/webp", 1 + (bits & 0x3fffu), 1 + ((bits >> 14) & 0x3fffu)};
        }
        return {"image/webp"};
    }
    if (data.startsWith("\xff\xd8")) {
        for (qsizetype i = 2; i + 9 < n;) {
            if (p[i++] != 0xff)
                continue;
            if (p[i] == 0xff)
                continue;
            auto marker = p[i++];
            if (marker == 0xd8 || marker == 0xd9)
                continue;
            if (marker >= 0xc0 && marker <= 0xcf && marker != 0xc4 && marker != 0xc8 && marker != 0xcc)
                return {"image/jpeg", qFromBigEndian<quint16>(p + i + 5), qFromBigEndian<quint16>(p + i + 3)};
            i += std::max<int>(2, qFromBigEndian<quint16>(p + i));
        }
    }
    return {};
}

QString cacheRoot()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/clavis/clipboard";
}
QString cacheImage(const QString &id, const QByteArray &bytes, const QString &mime)
{
    auto dir = cacheRoot();
    if (!QDir().mkpath(dir) || QFileInfo(dir).isSymLink() ||
        !QFile::setPermissions(dir, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner))
        return {};
    const auto digest = QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex().left(16);
    const auto suffix = mime == "image/jpeg" ? QStringLiteral("jpg") : mime.section('/', 1);
    const auto path = dir + "/entry-" + id + "-" + QString::fromLatin1(digest) + "." + suffix;
    QFileInfo existing(path);
    if (existing.isSymLink())
        return {};
    if (!existing.exists()) {
        QSaveFile file(path);
        if (!file.open(QIODevice::WriteOnly) || !file.setPermissions(QFile::ReadOwner | QFile::WriteOwner) ||
            file.write(bytes) != bytes.size() || !file.commit())
            return {};
    } else if (!existing.isFile() || existing.size() != bytes.size() ||
               !QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner))
        return {};
    return QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded);
}

QJsonObject base(const QString &id)
{
    return {{"id", id},
            {"payloadKind", "binary"},
            {"textSubtype", QJsonValue::Null},
            {"icon", "data_object"},
            {"preview", ""},
            {"searchText", ""},
            {"previewUrl", ""},
            {"mimeType", ""},
            {"byteSize", 0},
            {"width", 0},
            {"height", 0},
            {"fileCount", 0},
            {"files", QJsonArray()},
            {"fileOperation", QJsonValue::Null},
            {"operation", QJsonValue::Null},
            {"multiline", false},
            {"lineCount", 0},
            {"restorable", true}};
}
void setImage(QJsonObject &entry, const Image &image)
{
    entry["payloadKind"] = "image";
    entry["icon"] = "image";
    entry["mimeType"] = image.mime;
    entry["width"] = qint64(image.width);
    entry["height"] = qint64(image.height);
}

bool isCode(const QString &name)
{
    static const QSet<QString> names = {"makefile", "cmakelists.txt", "dockerfile"};
    static const QSet<QString> extensions = {"c",   "h",   "cc", "cpp", "cxx", "hpp",  "rs",   "py",
                                             "js",  "jsx", "ts", "tsx", "lua", "qml",  "java", "kt",
                                             "kts", "go",  "rb", "php", "sh",  "bash", "zsh",  "fish"};
    return names.contains(name.toLower()) || extensions.contains(QFileInfo(name).suffix().toLower());
}

QJsonObject fileMetadata(const QString &uri, bool preview)
{
    const QUrl url(uri);
    const auto path = url.path(QUrl::FullyDecoded);
    const bool local = url.scheme() == "file" &&
                       (url.authority().isEmpty() || url.authority() == "localhost") &&
                       path.startsWith('/') && !path.contains(QChar::Null);
    auto name = QFileInfo(QDir::cleanPath(path)).fileName();
    if (name.isEmpty() || name == ".")
        name = url.authority().isEmpty() ? url.scheme() : url.authority();
    bool exists = false, readable = false, directory = false, sizeKnown = false;
    qint64 size = 0;
    QJsonValue modified = QJsonValue::Null;
    QString status = local ? "unavailable" : "remote";
    if (local) {
        const auto native = QFile::encodeName(path);
        struct stat st{};
        if (::stat(native.constData(), &st) == 0) {
            exists = true;
            readable = ::access(native.constData(), R_OK) == 0;
            directory = S_ISDIR(st.st_mode);
            sizeKnown = S_ISREG(st.st_mode) && readable;
            if (sizeKnown)
                size = st.st_size;
            modified = double(st.st_mtim.tv_sec) + st.st_mtim.tv_nsec / 1e9;
            status = readable ? "available" : "unreadable";
        } else if (errno == ENOENT)
            status = "missing";
        else if (errno == EACCES || errno == EPERM)
            status = "unreadable";
    }
    // Extension lookup only: listing a file, including a remote reference,
    // must not open it. Only explicit inspection may read a local raster header.
    const auto type = QMimeDatabase().mimeTypeForFile(name, QMimeDatabase::MatchExtension);
    const QString mime = directory          ? QStringLiteral("inode/directory")
                         : type.isDefault() ? QString()
                                            : type.name();
    QString theme = mime.isEmpty() ? QStringLiteral("application/octet-stream") : mime;
    QString category = "file", icon = "file_present", previewUrl;
    QJsonObject fields;
    if (directory) {
        category = icon = theme = "folder";
    } else if (mime.startsWith("image/")) {
        category = icon = "image";
        static const QSet<QString> raster = {"image/png", "image/jpeg", "image/gif", "image/webp"};
        if (preview && sizeKnown && size <= MaxPayload && raster.contains(mime)) {
            QFile file(path);
            if (file.open(QIODevice::ReadOnly)) {
                const auto image = imageInfo(file.read(65536));
                if (!image.mime.isEmpty() && !image.tooLarge()) {
                    previewUrl = uri;
                    fields["width"] = qint64(image.width);
                    fields["height"] = qint64(image.height);
                }
            }
            if (file.error() != QFile::NoError) {
                previewUrl.clear();
                readable = sizeKnown = false;
                size = 0;
                status = "unreadable";
            }
        }
    } else if (mime.startsWith("video/")) {
        category = "video";
        icon = "video_file";
    } else if (mime.startsWith("audio/")) {
        category = "audio";
        icon = "audio_file";
    } else if (mime == "application/pdf") {
        category = "pdf";
        icon = "picture_as_pdf";
    } else if (isCode(name)) {
        category = icon = "code";
    } else if (mime.startsWith("text/")) {
        category = "document";
        icon = "description";
    }
    fields["uri"] = uri;
    fields["local"] = local;
    fields["exists"] = exists;
    fields["readable"] = readable;
    fields["directory"] = directory;
    fields["byteSize"] = size;
    fields["sizeKnown"] = sizeKnown;
    fields["metadataAvailable"] = exists;
    fields["metadataStatus"] = status;
    fields["modifiedTime"] = modified;
    fields["mimeType"] = mime;
    fields["themeIcon"] = theme.replace('/', '-');
    fields["category"] = category;
    fields["icon"] = icon;
    fields["previewUrl"] = previewUrl;
    fields["name"] = name;
    fields["parent"] =
        local ? QFileInfo(QDir::cleanPath(path)).path() : url.scheme() + "://" + url.authority();
    return fields;
}

// Validate the whole URI list before doing any metadata lookups. A literal
// path or a mixed text/URI payload is still plain text.
bool files(QJsonObject &entry, QStringView text, bool preview, bool restoring)
{
    static const QSet<QString> schemes = {"afc",    "computer", "dav",     "davs", "desktop",
                                          "file",   "ftp",      "gphoto2", "mtp",  "network",
                                          "recent", "sftp",     "smb",     "trash"};
    QString operation;
    QList<QStringView> urls;
    qsizetype start = 0;
    for (qsizetype i = 0; i <= text.size(); ++i) {
        if (i < text.size() && text[i] != '\r' && text[i] != '\n')
            continue;
        auto line = text.sliced(start, i - start).trimmed();
        start = i + 1;
        if (line.isEmpty() || line.startsWith('#'))
            continue;
        if (operation.isEmpty() && urls.isEmpty() &&
            (line.compare(u"copy", Qt::CaseInsensitive) == 0 ||
             line.compare(u"cut", Qt::CaseInsensitive) == 0)) {
            operation = line.toString().toLower();
            continue;
        }
        const auto colon = line.indexOf(':');
        if (colon <= 0 || colon > 8 || !schemes.contains(line.first(colon).toString().toLower()) ||
            std::any_of(line.begin(), line.end(), [](QChar ch) { return ch.isSpace(); }))
            return false;
        urls.append(line);
    }
    if (urls.isEmpty())
        return false;
    entry["payloadKind"] = urls.size() == 1 ? "file" : "file-list";
    entry["mimeType"] = operation.isEmpty() ? "text/uri-list" : "x-special/gnome-copied-files";
    if (restoring)
        return true;
    QJsonArray metadata;
    for (const auto uri : urls)
        metadata.append(fileMetadata(uri.toString(), preview));
    entry["files"] = metadata;
    entry["fileCount"] = qint64(metadata.size());
    if (!operation.isEmpty()) {
        entry["operation"] = operation;
        entry["fileOperation"] = operation;
    }
    entry["icon"] = metadata.size() == 1 ? metadata.first().toObject().value("icon").toString()
                                         : QStringLiteral("file_copy");
    return true;
}

void textFields(QJsonObject &entry, const QString &text, bool details)
{
    int count = 0, lines = text.isEmpty() ? 0 : 1, nonempty = 0;
    bool content = false;
    qsizetype previewEnd = text.size(), detailEnd = text.size();
    for (qsizetype i = 0; i < text.size(); ++i) {
        const QChar ch = text[i];
        if (!ch.isLowSurrogate()) {
            if (count == 4096)
                previewEnd = i;
            if (count == DetailLimit)
                detailEnd = i;
            ++count;
        }
        if (ch == '\r' || ch == '\n') {
            if (ch != '\n' || i == 0 || text[i - 1] != '\r')
                ++lines;
            if (content)
                ++nonempty;
            content = false;
        } else if (!ch.isSpace())
            content = true;
    }
    if (content)
        ++nonempty;
    const auto stripped = QStringView(text).trimmed();
    const bool link = details && (stripped.startsWith(u"http://") || stripped.startsWith(u"https://")) &&
                      !stripped.contains(' ');
    entry["payloadKind"] = "text";
    entry["mimeType"] = "text/plain;charset=utf-8";
    entry["icon"] = link ? "link" : "content_paste";
    entry["textSubtype"] = link ? "url" : "plain";
    entry["preview"] = details ? text.left(previewEnd) : text;
    entry["multiline"] = nonempty > 1;
    entry["lineCount"] = nonempty;
    if (details) {
        entry["searchText"] = text.left(detailEnd);
        entry["characterCount"] = count;
        entry["textLineCount"] = lines;
        entry["textTruncated"] = count > DetailLimit;
        entry["detailTextLimit"] = DetailLimit;
    }
}
} // namespace

QJsonObject summary(const QString &id, const QString &preview)
{
    auto entry = base(id);
    static const QRegularExpression marker(
        R"(^\[\[ binary data [0-9.]+ [A-Za-z]+ ([^ ]+) ([0-9]+)x([0-9]+) \]\]$)");
    auto match = marker.match(preview);
    if (match.hasMatch()) {
        auto format = match.captured(1).toLower();
        setImage(entry, {format == "jpg" ? QStringLiteral("image/jpeg") : "image/" + format,
                         match.captured(2).toUInt(), match.captured(3).toUInt()});
    } else if (!files(entry, preview, false, false))
        textFields(entry, preview, false);
    return entry;
}

Result inspect(const QString &id, const QByteArray &bytes, bool restoring, QJsonObject fields)
{
    auto entry = base(id);
    entry["byteSize"] = qint64(bytes.size());
    const auto image = imageInfo(bytes);
    if (!image.mime.isEmpty()) {
        if (image.tooLarge())
            return fail(Failure, "clipboard_image_decode_failed", "image dimensions exceed the safe limit",
                        fields);
        setImage(entry, image);
        if (!restoring) {
            const auto url = cacheImage(id, bytes, image.mime);
            if (url.isEmpty())
                return fail(Failure, "clipboard_preview_failed", "unable to cache clipboard preview", fields);
            entry["previewUrl"] = url;
        }
    } else if (bytes.isValidUtf8() && std::none_of(bytes.begin(), bytes.end(), [](unsigned char c) {
                   return c < 32 && c != '\n' && c != '\r' && c != '\t';
               })) {
        QStringDecoder decoder(QStringDecoder::Utf8, QStringConverter::Flag::ConvertInitialBom);
        const QString text = decoder(bytes);
        if (!files(entry, text, true, restoring))
            textFields(entry, text, true);
    } else
        entry["mimeType"] = "application/octet-stream";
    for (auto it = entry.constBegin(); it != entry.constEnd(); ++it)
        fields[it.key()] = it.value();
    return {Success, fields, "Clipboard entry inspected"};
}

bool removePreviews(const QString &id)
{
    const QDir root(cacheRoot());
    if (QFileInfo(root.path()).isSymLink())
        return false;
    if (!root.exists())
        return !QFileInfo::exists(root.path());
    if (!root.isReadable())
        return false;
    static const QRegularExpression cached(R"(^entry-([0-9]+)-[0-9a-f]{16}\.(png|jpg|webp|gif)$)");
    bool ok = true;
    for (const auto &name : root.entryList({"entry-*"}, QDir::Files | QDir::NoSymLinks)) {
        auto match = cached.match(name);
        if (!match.hasMatch() || (!id.isEmpty() && match.captured(1) != id))
            continue;
        if (!QFile::remove(root.filePath(name)))
            ok = false;
    }
    return ok;
}
} // namespace Clipboard

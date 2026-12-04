// Tasks singleton (zeroos-files.md sections 2, 9 and 13).
#include "tasks.h"
#include "paths.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

namespace {
const QString kId = QStringLiteral("id");
const QString kText = QStringLiteral("text");
const QString kDone = QStringLiteral("done");
const QString kCreated = QStringLiteral("created");
}

Tasks::Tasks(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { reload(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { reload(); });
    reload();
}

QVariantList Tasks::tasks() const
{
    return m_tasks;
}

bool Tasks::available() const
{
    return m_available;
}

bool Tasks::readOnly() const
{
    return m_readOnly;
}

QString Tasks::error() const
{
    return m_error;
}

// Watch the file when it exists, and its folder (or the parent while it is missing): a write
// replaces the file by rename, which ends a watch on the old file.
void Tasks::rewatch()
{
    const QStringList old = m_watcher.files() + m_watcher.directories();
    if (!old.isEmpty()) {
        m_watcher.removePaths(old);
    }
    const QString dir = ZeroosFiles::dataDir();
    m_watcher.addPath(QFileInfo::exists(dir) ? dir : QFileInfo(dir).absolutePath());
    if (QFileInfo::exists(ZeroosFiles::tasksPath())) {
        m_watcher.addPath(ZeroosFiles::tasksPath());
    }
}

void Tasks::reload()
{
    m_tasks.clear();
    m_available = false;
    m_readOnly = false;
    m_error.clear();
    QFile file(ZeroosFiles::tasksPath());
    if (file.exists()) {
        if (file.size() > maxFileBytes) {
            m_error = QStringLiteral("tasks file is larger than 1 MB");
            m_readOnly = true;
        } else if (!file.open(QIODevice::ReadOnly)) {
            m_error = QStringLiteral("tasks file could not be opened");
            m_readOnly = true;
        } else {
            QJsonParseError parseError;
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseError);
            const QJsonObject root = doc.object();
            if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
                m_error = QStringLiteral("tasks file is not valid JSON");
                m_readOnly = true;
            } else {
                m_available = true;
                m_readOnly = root.value(QStringLiteral("version")).toInt() != schemaVersion;
                if (m_readOnly) {
                    m_error = QStringLiteral("tasks file of another version");
                }
                for (const QJsonValue &v : root.value(QStringLiteral("tasks")).toArray()) {
                    const QJsonObject o = v.toObject();
                    m_tasks.append(QVariantMap{{kId, o.value(kId).toString()}, {kText, o.value(kText).toString()},
                                               {kDone, o.value(kDone).toBool()}, {kCreated, o.value(kCreated).toString()}});
                }
            }
        }
    }
    rewatch();
    Q_EMIT changed();
}

// Checks the limits and the shape of every entry; returns the reason of the first failure.
QString Tasks::validate(const QVariantList &list)
{
    if (list.size() > maxTasks) {
        return QStringLiteral("more than 500 tasks");
    }
    for (const QVariant &v : list) {
        const QVariantMap m = v.toMap();
        const QString text = m.value(kText).toString();
        if (m.value(kId).toString().isEmpty() || text.isEmpty()) {
            return QStringLiteral("a task has no id or no text");
        }
        if (text.size() > maxTextLength) {
            return QStringLiteral("a task text is longer than 500 characters");
        }
    }
    return QString();
}

bool Tasks::write(const QVariantList &list)
{
    if (m_readOnly) {
        m_error = QStringLiteral("tasks file of another version");
        Q_EMIT changed();
        return false;
    }
    if (const QString why = validate(list); !why.isEmpty()) {
        m_error = why;
        Q_EMIT changed();
        return false;
    }
    QJsonArray array;
    for (const QVariant &v : list) {
        const QVariantMap m = v.toMap();
        array.append(QJsonObject{{kId, m.value(kId).toString()}, {kText, m.value(kText).toString()},
                                 {kDone, m.value(kDone).toBool()}, {kCreated, m.value(kCreated).toString()}});
    }
    const QByteArray bytes = QJsonDocument(QJsonObject{{QStringLiteral("version"), schemaVersion},
                                                       {QStringLiteral("tasks"), array}}).toJson(QJsonDocument::Compact);
    if (bytes.size() > maxFileBytes) {
        m_error = QStringLiteral("tasks file would be larger than 1 MB");
        Q_EMIT changed();
        return false;
    }
    const QString dir = ZeroosFiles::dataDir();
    if (!QFileInfo::exists(dir)) {
        if (!QDir().mkpath(dir)) {
            m_error = QStringLiteral("could not create the tasks folder");
            Q_EMIT changed();
            return false;
        }
        QFile::setPermissions(dir, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    }
    // QSaveFile writes a temporary file in the same folder and renames it over the old one on
    // commit(), so a reader never sees a partial file (design section 9).
    QSaveFile file(ZeroosFiles::tasksPath());
    if (!file.open(QIODevice::WriteOnly) || !file.setPermissions(QFile::ReadOwner | QFile::WriteOwner)
        || file.write(bytes) != bytes.size() || !file.commit()) {
        file.cancelWriting();
        m_error = QStringLiteral("could not save the tasks file");
        Q_EMIT changed();
        return false;
    }
    reload();
    return true;
}

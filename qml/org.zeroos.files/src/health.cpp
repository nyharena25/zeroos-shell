// Health singleton (zeroos-files.md section 17).
#include "health.h"
#include "paths.h"

#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>

Health::Health(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { reload(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { reload(); });
    reload();
}

QVariantMap Health::report() const
{
    return m_report;
}

bool Health::available() const
{
    return m_available;
}

QString Health::error() const
{
    return m_error;
}

int Health::age() const
{
    return m_modified.isValid() ? int(m_modified.secsTo(QDateTime::currentDateTimeUtc())) : -1;
}

// zeroos-health replaces the file by rename, which ends a watch on it, so its folder is watched
// too, or the folder's parent while the folder is missing.
void Health::rewatch()
{
    const QStringList old = m_watcher.files() + m_watcher.directories();
    if (!old.isEmpty()) {
        m_watcher.removePaths(old);
    }
    const QFileInfo file(ZeroosFiles::healthPath());
    const QString dir = file.absolutePath();
    m_watcher.addPath(QFileInfo::exists(dir) ? dir : QFileInfo(dir).absolutePath());
    if (file.exists()) {
        m_watcher.addPath(file.absoluteFilePath());
    }
}

void Health::reload()
{
    m_report.clear();
    m_available = false;
    m_error.clear();
    m_modified = QDateTime();
    QFile file(ZeroosFiles::healthPath());
    if (file.exists()) {
        m_modified = QFileInfo(file).lastModified().toUTC();
        if (file.size() > maxFileBytes) {
            m_error = QStringLiteral("health file is larger than 256 KiB");
        } else if (!file.open(QIODevice::ReadOnly)) {
            m_error = QStringLiteral("health file could not be opened");
        } else {
            QJsonParseError parseError;
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseError);
            if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
                m_error = QStringLiteral("health file is not a JSON object");
            } else {
                m_report = doc.object().toVariantMap();
                m_available = true;
            }
        }
    }
    rewatch();
    Q_EMIT changed();
}

// The two fixed paths (zeroos-files.md section 1).
#include "paths.h"

#include <QStandardPaths>

namespace ZeroosFiles {

QString dataDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/zeroos");
}

QString agendaPath()
{
    return dataDir() + QStringLiteral("/agenda.ics");
}

QString tasksPath()
{
    return dataDir() + QStringLiteral("/tasks.json");
}

#ifndef ZEROOS_HEALTH_PATH
#define ZEROOS_HEALTH_PATH "/run/zeroos/health.json"
#endif

QString healthPath()
{
    return QStringLiteral(ZEROOS_HEALTH_PATH);
}

} // namespace ZeroosFiles

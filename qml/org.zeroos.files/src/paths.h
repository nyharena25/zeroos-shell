/**
 * @file paths.h
 * @brief The two fixed files of org.zeroos.files (ZeroOS zeroos-files.md section 1, OS-236).
 *
 * The module never takes a path from QML: these functions are the only place a path is made,
 * so a plasmoid cannot use the module to open any other file.
 */
#pragma once

#include <QString>

namespace ZeroosFiles {

/**
 * @brief The folder that holds both files: `$XDG_DATA_HOME/zeroos`.
 * @return Absolute path without a trailing slash; the folder may not exist yet.
 */
QString dataDir();

/**
 * @brief The agenda file the owner's calendar exports to (OS-235).
 * @return `$XDG_DATA_HOME/zeroos/agenda.ics`.
 */
QString agendaPath();

/**
 * @brief The tasks file shared by the Today hub and spacedesk (OS-229).
 * @return `$XDG_DATA_HOME/zeroos/tasks.json`.
 */
QString tasksPath();

/**
 * @brief The health report zeroos-health writes (zeroos-files.md section 17, OS-243).
 * @return `/run/zeroos/health.json`, or the path the unit test is built with
 *         (compile definition `ZEROOS_HEALTH_PATH`); QML can never change it.
 */
QString healthPath();

} // namespace ZeroosFiles

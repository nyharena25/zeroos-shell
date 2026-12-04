/**
 * @file tasks.h
 * @brief The `Tasks` QML singleton: the owner's task list in `tasks.json`
 *        (ZeroOS zeroos-files.md section 2, zeroos-today.md section 4; OS-229, OS-237).
 */
#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

/**
 * @brief Reads `$XDG_DATA_HOME/zeroos/tasks.json` and replaces it as a whole, atomically, with
 *        mode 0600.
 *
 * Format: `{"version":1,"tasks":[{"id":string,"text":string,"done":bool,"created":string}]}`.
 * A file of another version is shown but never written (readOnly). The current reading is kept
 * in the tasks property until the next read. Runs on the QML thread; not thread-safe.
 */
class Tasks : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    /** The tasks of the last reading, each a map with id, text, done and created. */
    Q_PROPERTY(QVariantList tasks READ tasks NOTIFY changed)
    /** True when the file exists and was read. */
    Q_PROPERTY(bool available READ available NOTIFY changed)
    /** True when the file has another schema version: shown, never written. */
    Q_PROPERTY(bool readOnly READ readOnly NOTIFY changed)
    /** Why the last read or write failed, in English; empty otherwise. */
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    /** The only schema version written and accepted for writing. */
    static constexpr int schemaVersion = 1;
    /** Most tasks in the file (design section 2). */
    static constexpr int maxTasks = 500;
    /** Longest task text, in characters (design section 2). */
    static constexpr int maxTextLength = 500;
    /** Largest tasks file, in bytes (1 MB, design section 2). */
    static constexpr qint64 maxFileBytes = 1024 * 1024;

    /**
     * @brief Creates the singleton, reads the file once and starts watching it.
     * @param parent QObject parent, normally the QML engine.
     */
    explicit Tasks(QObject *parent = nullptr);

    /** @return The value of the tasks property. */
    QVariantList tasks() const;
    /** @return The value of the available property. */
    bool available() const;
    /** @return The value of the readOnly property. */
    bool readOnly() const;
    /** @return The value of the error property. */
    QString error() const;

    /**
     * @brief Replaces the whole file with a new list, atomically.
     * @param list Maps with `id` (string), `text` (string, 1 to maxTextLength characters),
     *        `done` (bool) and `created` (ISO 8601 string).
     * @return true when the new file is in place; false, with error set and the old file
     *         untouched, when the file is read only, a limit is exceeded, an entry is malformed or
     *         the disk refuses the write.
     *
     * Creates the folder with mode 0700 when missing; the file gets mode 0600.
     */
    Q_INVOKABLE bool write(const QVariantList &list);

    /** @brief Reads the file again into the properties and emits changed(). */
    Q_INVOKABLE void reload();

Q_SIGNALS:
    /** Emitted after every read and write, and when the file changes on disk. */
    void changed();

private:
    void rewatch();
    static QString validate(const QVariantList &list);
    QVariantList m_tasks;
    bool m_available = false;
    bool m_readOnly = false;
    QString m_error;
    QFileSystemWatcher m_watcher;
};

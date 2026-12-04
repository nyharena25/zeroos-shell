/**
 * @file health.h
 * @brief The `Health` QML singleton: the report zeroos-health writes, read only
 *        (ZeroOS zeroos-files.md section 17, OS-239, OS-243).
 */
#pragma once

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

/**
 * @brief Reads `/run/zeroos/health.json` and passes its JSON object to QML unchanged.
 *
 * Never writes the file and never interprets the figures: which fields exist is zeroos-health's
 * design. Files over maxFileBytes or that are not a JSON object are refused. The last reading is
 * kept in the report property. Runs on the QML thread; not thread-safe.
 */
class Health : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    /** The report's JSON object as a map; empty when not available. */
    Q_PROPERTY(QVariantMap report READ report NOTIFY changed)
    /** True when the file exists and holds a JSON object. */
    Q_PROPERTY(bool available READ available NOTIFY changed)
    /** Why the last reading failed, in English; empty when available or when the file is missing. */
    Q_PROPERTY(QString error READ error NOTIFY changed)
    /** Seconds since the file was last changed at the last reading, or -1 when there is no file. */
    Q_PROPERTY(int age READ age NOTIFY changed)

public:
    /** Largest health file accepted, in bytes (256 KiB, design section 17). */
    static constexpr qint64 maxFileBytes = 256 * 1024;

    /**
     * @brief Creates the singleton, reads the file once and starts watching it.
     * @param parent QObject parent, normally the QML engine.
     */
    explicit Health(QObject *parent = nullptr);

    /** @return The value of the report property. */
    QVariantMap report() const;
    /** @return The value of the available property. */
    bool available() const;
    /** @return The value of the error property. */
    QString error() const;
    /** @return The value of the age property. */
    int age() const;

    /** @brief Reads the file again into the properties and emits changed(). */
    Q_INVOKABLE void reload();

Q_SIGNALS:
    /** Emitted after every reading and when the file changes on disk. */
    void changed();

private:
    void rewatch();
    QVariantMap m_report;
    bool m_available = false;
    QString m_error;
    QDateTime m_modified;
    QFileSystemWatcher m_watcher;
};

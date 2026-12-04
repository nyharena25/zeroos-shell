/**
 * @file agenda.h
 * @brief The `Agenda` QML singleton: today's events from the owner's agenda file
 *        (ZeroOS zeroos-files.md section 2, OS-235, OS-237).
 */
#pragma once

#include <QDate>
#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

/**
 * @brief Reads `$XDG_DATA_HOME/zeroos/agenda.ics` (read only) and answers which events occur on a
 *        day, with repeat rules and time zones applied by KCalendarCore.
 *
 * Nothing is kept between calls: each eventsOn() parses the file again and frees it. Files over
 * maxFileBytes are refused. Runs on the QML thread; not thread-safe.
 */
class Agenda : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    /** True when the file exists and the last parse succeeded. */
    Q_PROPERTY(bool available READ available NOTIFY statusChanged)
    /** Why the last parse failed, in English; empty when available or when the file is missing. */
    Q_PROPERTY(QString error READ error NOTIFY statusChanged)

public:
    /** Largest agenda file accepted, in bytes (2 MB, design section 2). */
    static constexpr qint64 maxFileBytes = 2 * 1024 * 1024;
    /** Most occurrences returned for one day (design section 2). */
    static constexpr int maxOccurrences = 200;

    /**
     * @brief Creates the singleton and starts watching the agenda file and its folder.
     * @param parent QObject parent, normally the QML engine.
     */
    explicit Agenda(QObject *parent = nullptr);

    /** @return The value of the available property. */
    bool available() const;
    /** @return The value of the error property. */
    QString error() const;

    /**
     * @brief The occurrences that overlap a day in the local time zone, sorted by start.
     * @param day The day to list.
     * @return One map per occurrence with `uid` (string, the event's iCalendar UID), `title`
     *         (string), `location` (string), `allDay` (bool), `start` and `end` (local
     *         date-times); at most maxOccurrences entries. An empty list
     *         when the file is missing, too large or unreadable (see available and error).
     */
    Q_INVOKABLE QVariantList eventsOn(const QDate &day);

Q_SIGNALS:
    /** Emitted when the agenda file appears, changes or disappears; call eventsOn() again. */
    void changed();
    /** Emitted after each eventsOn() call, when available and error may have changed. Kept
     *  apart from changed() so a QML handler of changed() that calls eventsOn() does not loop. */
    void statusChanged();

private:
    void rewatch();
    bool m_available = false;
    QString m_error;
    QFileSystemWatcher m_watcher;
};

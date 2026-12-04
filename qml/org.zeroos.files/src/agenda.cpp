// Agenda singleton (zeroos-files.md sections 2, 9 and 13).
#include "agenda.h"
#include "paths.h"

#include <KCalendarCore/Event>
#include <KCalendarCore/FileStorage>
#include <KCalendarCore/ICalFormat>
#include <KCalendarCore/MemoryCalendar>
#include <KCalendarCore/OccurrenceIterator>

#include <QDir>
#include <QFileInfo>
#include <QSet>
#include <QTimeZone>
#include <algorithm>

Agenda::Agenda(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { rewatch(); Q_EMIT changed(); });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { rewatch(); Q_EMIT changed(); });
    rewatch();
}

bool Agenda::available() const
{
    return m_available;
}

QString Agenda::error() const
{
    return m_error;
}

// Watch the file when it exists, and always its folder (or the parent while it is missing), so a
// file replaced by rename or created later is noticed.
void Agenda::rewatch()
{
    const QStringList old = m_watcher.files() + m_watcher.directories();
    if (!old.isEmpty()) {
        m_watcher.removePaths(old);
    }
    const QString dir = ZeroosFiles::dataDir();
    m_watcher.addPath(QFileInfo::exists(dir) ? dir : QFileInfo(dir).absolutePath());
    if (QFileInfo::exists(ZeroosFiles::agendaPath())) {
        m_watcher.addPath(ZeroosFiles::agendaPath());
    }
}

QVariantList Agenda::eventsOn(const QDate &day)
{
    QVariantList out;
    const QFileInfo info(ZeroosFiles::agendaPath());
    m_available = false;
    m_error.clear();
    if (!info.exists()) {
        Q_EMIT statusChanged();
        return out;
    }
    if (info.size() > maxFileBytes) {
        m_error = QStringLiteral("agenda file is larger than 2 MB");
        Q_EMIT statusChanged();
        return out;
    }
    const QTimeZone zone = QTimeZone::systemTimeZone();
    auto calendar = KCalendarCore::MemoryCalendar::Ptr(new KCalendarCore::MemoryCalendar(zone));
    KCalendarCore::FileStorage storage(calendar, info.absoluteFilePath(), new KCalendarCore::ICalFormat);
    if (!storage.load()) {
        m_error = QStringLiteral("agenda file could not be read as iCalendar");
        Q_EMIT statusChanged();
        return out;
    }
    // Local wall-clock times (Qt::LocalTime), not QDateTime built on the QTimeZone object: in the
    // box that object gave a wrong offset once the value reached QML (V-SH93, 2026-12-04).
    const QDateTime from(day, QTime(0, 0));
    const QDateTime to = from.addDays(1).addMSecs(-1);
    KCalendarCore::OccurrenceIterator it(*calendar, from, to);
    while (it.hasNext() && out.size() < maxOccurrences) {
        it.next();
        const auto event = it.incidence().dynamicCast<KCalendarCore::Event>();
        if (!event) {
            continue;   // to-dos and journals are not agenda events
        }
        // A floating time (no zone in the file) is a wall-clock time wherever the owner is: keep it
        // as it is. A time with a zone or in UTC is converted to the local zone.
        const QDateTime occurrence = it.occurrenceStartDate();
        const QDateTime start = occurrence.timeSpec() == Qt::LocalTime
            ? QDateTime(occurrence.date(), occurrence.time())
            : occurrence.toLocalTime();
        const qint64 length = event->dtStart().secsTo(event->dtEnd());
        out.append(QVariantMap{
            {QStringLiteral("uid"), event->uid()},
            {QStringLiteral("title"), event->summary()},
            {QStringLiteral("location"), event->location()},
            {QStringLiteral("allDay"), event->allDay()},
            {QStringLiteral("start"), start},
            {QStringLiteral("end"), start.addSecs(std::max<qint64>(length, 0))},
        });
    }
    // KCalendarCore's occurrence iterator and its per-day lookup both leave out all-day
    // (date-only) events when the local zone and the events' floating dates differ (seen in the
    // box on 2026-12-04, V-SH93), so all-day events are matched here by date: inside their dates
    // for single events, through the repeat rule for repeating ones.
    QSet<QString> seen;
    for (const QVariant &v : std::as_const(out)) {
        seen.insert(v.toMap().value(QStringLiteral("uid")).toString());
    }
    const auto allEvents = calendar->rawEvents();
    for (const auto &event : allEvents) {
        if (out.size() >= maxOccurrences) {
            break;
        }
        if (!event->allDay() || seen.contains(event->uid())) {
            continue;
        }
        const QDate first = event->dtStart().date();
        const QDate last = std::max(event->dtEnd().date(), first);   // inclusive end date
        const bool onDay = event->recurs() ? event->recursOn(day, zone) : (first <= day && day <= last);
        if (!onDay) {
            continue;
        }
        const QDateTime start(day, QTime(0, 0));
        out.append(QVariantMap{
            {QStringLiteral("uid"), event->uid()},
            {QStringLiteral("title"), event->summary()},
            {QStringLiteral("location"), event->location()},
            {QStringLiteral("allDay"), true},
            {QStringLiteral("start"), start},
            {QStringLiteral("end"), start.addDays(1)},
        });
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("start")).toDateTime() < b.toMap().value(QStringLiteral("start")).toDateTime();
    });
    m_available = true;
    Q_EMIT statusChanged();
    return out;
}

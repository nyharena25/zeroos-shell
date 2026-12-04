// V-SH93 (zeroos-files.md section 15): agenda parsing with fixture files in Qt's test data folder.
#include "agenda.h"
#include "paths.h"

#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QTest>

class TestAgenda : public QObject
{
    Q_OBJECT

    // Writes the agenda fixture; content is the text between BEGIN:VCALENDAR and END:VCALENDAR.
    static void writeAgenda(const QByteArray &events)
    {
        QDir().mkpath(ZeroosFiles::dataDir());
        QFile f(ZeroosFiles::agendaPath());
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//ZeroOS//test//EN\r\n" + events + "END:VCALENDAR\r\n");
    }

    static QStringList titles(const QVariantList &list)
    {
        QStringList out;
        for (const QVariant &v : list) {
            out << v.toMap().value(QStringLiteral("title")).toString();
        }
        return out;
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QDir(ZeroosFiles::dataDir()).removeRecursively();
    }

    void missingFileIsNotAvailable()
    {
        QFile::remove(ZeroosFiles::agendaPath());
        Agenda agenda;
        QVERIFY(agenda.eventsOn(QDate(2026, 12, 4)).isEmpty());
        QVERIFY(!agenda.available());
        QVERIFY(agenda.error().isEmpty());
    }

    void singleAllDayAndRepeatingEvents()
    {
        writeAgenda(
            "BEGIN:VEVENT\r\nUID:a\r\nDTSTAMP:20261201T000000Z\r\nDTSTART:20261204T090000\r\nDTEND:20261204T100000\r\nSUMMARY:Standup\r\nLOCATION:Room 1\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:b\r\nDTSTAMP:20261201T000000Z\r\nDTSTART;VALUE=DATE:20261204\r\nDTEND;VALUE=DATE:20261205\r\nSUMMARY:Holiday\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:c\r\nDTSTAMP:20261201T000000Z\r\nDTSTART:20261106T140000\r\nDTEND:20261106T150000\r\nRRULE:FREQ=WEEKLY;BYDAY=FR\r\nSUMMARY:Weekly review\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:e\r\nDTSTAMP:20261201T000000Z\r\nDTSTART;VALUE=DATE:20250306\r\nDTEND;VALUE=DATE:20250307\r\nRRULE:FREQ=YEARLY\r\nSUMMARY:Birthday\r\nEND:VEVENT\r\n"
            "BEGIN:VEVENT\r\nUID:d\r\nDTSTAMP:20261201T000000Z\r\nDTSTART:20261205T090000\r\nDTEND:20261205T100000\r\nSUMMARY:Tomorrow\r\nEND:VEVENT\r\n");
        Agenda agenda;
        const QVariantList today = agenda.eventsOn(QDate(2026, 12, 4));   // a Friday
        QVERIFY(agenda.available());
        QCOMPARE(titles(today).size(), 3);
        QVERIFY(titles(today).contains(QStringLiteral("Standup")));
        QVERIFY(titles(today).contains(QStringLiteral("Holiday")));
        QVERIFY(titles(today).contains(QStringLiteral("Weekly review")));
        QVERIFY(!titles(today).contains(QStringLiteral("Tomorrow")));
        for (const QVariant &v : today) {
            const QVariantMap m = v.toMap();
            if (m.value(QStringLiteral("title")) == QStringLiteral("Holiday")) {
                QVERIFY(m.value(QStringLiteral("allDay")).toBool());
            }
            if (m.value(QStringLiteral("title")) == QStringLiteral("Standup")) {
                QCOMPARE(m.value(QStringLiteral("location")).toString(), QStringLiteral("Room 1"));
                QCOMPARE(m.value(QStringLiteral("start")).toDateTime().time(), QTime(9, 0));
                QCOMPARE(m.value(QStringLiteral("end")).toDateTime().time(), QTime(10, 0));
                // The instant must also read 09:00 in local time, as QML shows it.
                QCOMPARE(m.value(QStringLiteral("start")).toDateTime().toLocalTime().time(), QTime(9, 0));
            }
        }
        QVERIFY(titles(agenda.eventsOn(QDate(2026, 12, 11))).contains(QStringLiteral("Weekly review")));
        QVERIFY(!titles(agenda.eventsOn(QDate(2026, 12, 10))).contains(QStringLiteral("Weekly review")));
        QVERIFY(titles(agenda.eventsOn(QDate(2027, 3, 6))).contains(QStringLiteral("Birthday")));   // yearly all-day
        QVERIFY(!titles(agenda.eventsOn(QDate(2027, 3, 7))).contains(QStringLiteral("Birthday")));
    }

    void timeZonedEventLandsOnTheLocalDay()
    {
        // 23:30 UTC on 4 December is 5 December in UTC+3, 4 December in UTC-5.
        qputenv("TZ", "Europe/Moscow");
        writeAgenda("BEGIN:VEVENT\r\nUID:z\r\nDTSTAMP:20261201T000000Z\r\nDTSTART:20261204T233000Z\r\nDTEND:20261205T003000Z\r\nSUMMARY:Late call\r\nEND:VEVENT\r\n");
        Agenda agenda;
        QVERIFY(titles(agenda.eventsOn(QDate(2026, 12, 5))).contains(QStringLiteral("Late call")));
        qunsetenv("TZ");
    }

    void oversizedFileIsRefused()
    {
        writeAgenda(QByteArray(Agenda::maxFileBytes + 10, 'x'));
        Agenda agenda;
        QVERIFY(agenda.eventsOn(QDate(2026, 12, 4)).isEmpty());
        QVERIFY(!agenda.available());
        QVERIFY(agenda.error().contains(QStringLiteral("2 MB")));
    }

    void malformedFileIsRefused()
    {
        QFile f(ZeroosFiles::agendaPath());
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write("this is not a calendar\n");
        f.close();
        Agenda agenda;
        QVERIFY(agenda.eventsOn(QDate(2026, 12, 4)).isEmpty());
        QVERIFY(!agenda.available());
        QVERIFY(!agenda.error().isEmpty());
    }

    void cleanupTestCase()
    {
        QDir(ZeroosFiles::dataDir()).removeRecursively();
    }
};

QTEST_GUILESS_MAIN(TestAgenda)
#include "tst_agenda.moc"

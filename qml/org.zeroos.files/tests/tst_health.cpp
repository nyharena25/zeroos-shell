// V-SH98 (zeroos-files.md section 17): the health report is read as one map; missing, oversized
// and non-object files are refused; the file is never written. This test is built with
// ZEROOS_HEALTH_PATH pointing into its build folder, never /run/zeroos.
#include "health.h"
#include "paths.h"

#include <QFile>
#include <QTest>

class TestHealth : public QObject
{
    Q_OBJECT

    static void writeFile(const QByteArray &bytes)
    {
        QFile f(ZeroosFiles::healthPath());
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(bytes);
    }

    static QByteArray fileBytes()
    {
        QFile f(ZeroosFiles::healthPath());
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

private Q_SLOTS:
    void init()
    {
        QFile::remove(ZeroosFiles::healthPath());
    }

    void pathIsTheTestOne()
    {
        QVERIFY(ZeroosFiles::healthPath() != QStringLiteral("/run/zeroos/health.json"));
    }

    void missingFile()
    {
        Health health;
        QVERIFY(!health.available());
        QVERIFY(health.error().isEmpty());
        QCOMPARE(health.age(), -1);
    }

    void reportPassesThroughUnchanged()
    {
        const QByteArray bytes("{\"v\":2,\"status\":\"ok\",\"selinux\":\"enforcing\",\"root_used_pct\":41,\"reasons\":[]}");
        writeFile(bytes);
        Health health;
        QVERIFY(health.available());
        QCOMPARE(health.report().value(QStringLiteral("status")).toString(), QStringLiteral("ok"));
        QCOMPARE(health.report().value(QStringLiteral("root_used_pct")).toInt(), 41);
        QCOMPARE(health.report().value(QStringLiteral("selinux")).toString(), QStringLiteral("enforcing"));
        QVERIFY(health.age() >= 0);
        QCOMPARE(fileBytes(), bytes);   // never written
    }

    void nonObjectAndOversizedFilesAreRefused()
    {
        writeFile("[1,2,3]");
        Health a;
        QVERIFY(!a.available());
        QVERIFY(a.error().contains(QStringLiteral("JSON object")));
        writeFile(QByteArray(Health::maxFileBytes + 1, ' '));
        Health b;
        QVERIFY(!b.available());
        QVERIFY(b.error().contains(QStringLiteral("256 KiB")));
    }

    void cleanupTestCase()
    {
        QFile::remove(ZeroosFiles::healthPath());
    }
};

QTEST_GUILESS_MAIN(TestHealth)
#include "tst_health.moc"

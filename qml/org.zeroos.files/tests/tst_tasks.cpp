// V-SH94 (zeroos-files.md section 15): tasks file round trip, modes, versions and limits, in Qt's
// test data folder.
#include "paths.h"
#include "tasks.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QTest>

class TestTasks : public QObject
{
    Q_OBJECT

    static QVariantMap task(const QString &id, const QString &text, bool done = false)
    {
        return {{QStringLiteral("id"), id}, {QStringLiteral("text"), text}, {QStringLiteral("done"), done},
                {QStringLiteral("created"), QStringLiteral("2026-12-04T10:00:00")}};
    }

    static QByteArray fileBytes()
    {
        QFile f(ZeroosFiles::tasksPath());
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

private Q_SLOTS:
    void init()
    {
        QStandardPaths::setTestModeEnabled(true);
        QDir(ZeroosFiles::dataDir()).removeRecursively();
    }

    void missingFileThenFirstWriteCreatesFolderAndFile()
    {
        Tasks tasks;
        QVERIFY(!tasks.available());
        QVERIFY(tasks.write({task(QStringLiteral("1"), QStringLiteral("Buy milk"))}));
        QVERIFY(tasks.available());
        QCOMPARE(tasks.tasks().size(), 1);
        const auto dirPerms = QFileInfo(ZeroosFiles::dataDir()).permissions();
        QVERIFY(dirPerms.testFlag(QFile::ReadOwner) && dirPerms.testFlag(QFile::WriteOwner) && dirPerms.testFlag(QFile::ExeOwner));
        QVERIFY(!dirPerms.testFlag(QFile::ReadGroup) && !dirPerms.testFlag(QFile::ExeGroup));
        QVERIFY(!dirPerms.testFlag(QFile::ReadOther) && !dirPerms.testFlag(QFile::ExeOther));
    }

    void roundTripAndFileMode()
    {
        Tasks tasks;
        QVERIFY(tasks.write({task(QStringLiteral("1"), QStringLiteral("Write report")),
                             task(QStringLiteral("2"), QStringLiteral("Call Ana"), true)}));
        Tasks again;
        QCOMPARE(again.tasks().size(), 2);
        QCOMPARE(again.tasks().at(1).toMap().value(QStringLiteral("text")).toString(), QStringLiteral("Call Ana"));
        QVERIFY(again.tasks().at(1).toMap().value(QStringLiteral("done")).toBool());
        const auto perms = QFileInfo(ZeroosFiles::tasksPath()).permissions();
        QVERIFY(perms.testFlag(QFile::ReadOwner) && perms.testFlag(QFile::WriteOwner));
        QVERIFY(!perms.testFlag(QFile::ReadGroup) && !perms.testFlag(QFile::ReadOther));
        QVERIFY(fileBytes().startsWith("{\"tasks\":") || fileBytes().contains("\"version\":1"));
        // No temporary file is left beside it.
        QCOMPARE(QDir(ZeroosFiles::dataDir()).entryList(QDir::Files).size(), 1);
    }

    void otherVersionIsReadOnly()
    {
        QDir().mkpath(ZeroosFiles::dataDir());
        QFile f(ZeroosFiles::tasksPath());
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("{\"version\":2,\"tasks\":[{\"id\":\"9\",\"text\":\"From the future\",\"done\":false,\"created\":\"x\"}]}");
        f.close();
        const QByteArray before = fileBytes();
        Tasks tasks;
        QVERIFY(tasks.readOnly());
        QCOMPARE(tasks.tasks().size(), 1);
        QVERIFY(!tasks.write({task(QStringLiteral("1"), QStringLiteral("x"))}));
        QCOMPARE(fileBytes(), before);
    }

    void limitsAreRefusedAndTheOldFileStays()
    {
        Tasks tasks;
        QVERIFY(tasks.write({task(QStringLiteral("1"), QStringLiteral("Keep me"))}));
        const QByteArray before = fileBytes();
        QVariantList tooMany;
        for (int i = 0; i <= Tasks::maxTasks; ++i) {
            tooMany << task(QString::number(i), QStringLiteral("t"));
        }
        QVERIFY(!tasks.write(tooMany));
        QVERIFY(tasks.error().contains(QStringLiteral("500 tasks")));
        QVERIFY(!tasks.write({task(QStringLiteral("1"), QString(Tasks::maxTextLength + 1, QLatin1Char('a')))}));
        QVERIFY(tasks.error().contains(QStringLiteral("500 characters")));
        QVERIFY(!tasks.write({task(QStringLiteral("1"), QString())}));
        QCOMPARE(fileBytes(), before);
    }

    void malformedFileIsReadOnly()
    {
        QDir().mkpath(ZeroosFiles::dataDir());
        QFile f(ZeroosFiles::tasksPath());
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("not json");
        f.close();
        Tasks tasks;
        QVERIFY(tasks.readOnly());
        QVERIFY(!tasks.write({task(QStringLiteral("1"), QStringLiteral("x"))}));
        QCOMPARE(fileBytes(), QByteArray("not json"));
    }

    void cleanupTestCase()
    {
        QDir(ZeroosFiles::dataDir()).removeRecursively();
    }
};

QTEST_GUILESS_MAIN(TestTasks)
#include "tst_tasks.moc"

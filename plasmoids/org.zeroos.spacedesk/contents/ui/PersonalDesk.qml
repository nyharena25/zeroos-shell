// The Personal Space desktop (zeroos-spacedesk.md section 19, version 4, proposed). A sidebar on the
// left lists the Personal applications (Element, MemryNote, YT Music, Dolphin, browser, Tasks,
// History) with their state; the rest is a board of widgets: Important, Agenda, Tasks,
// Notifications, MemryNote and Element. Every widget reads a real source or says it is not
// connected yet; nothing is sample data (OS-255). Tasks and agenda come from org.zeroos.files, as on
// the Today hub; notifications from Plasma's notification model, Element's own split out; the
// Important list and the MemryNote quick note are kept in the applet's own configuration
// (privacy class L, this computer only). No command is run (OS-64) and nothing is recorded (OS-220).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.zeroos.files

Item {
    id: pd

    /** The spacedesk root: apps, events, time and the task helpers. */
    required property var desk
    /** Plasma's launcher model of the Personal applications. */
    required property var launchers

    /** Desktop entries Element uses for its notifications (Flatpak and native). */
    readonly property var elementEntries: ["im.riot.Riot", "element-desktop", "io.element.Element"]
    /** The Important list: [{ id, text, created }], from the applet's configuration. */
    readonly property var important: {
        try {
            const list = JSON.parse(String(Plasmoid.configuration.important || "[]"));
            return Array.isArray(list) ? list : [];
        } catch (e) {
            return [];
        }
    }
    /** Open tasks in the tasks file. */
    readonly property int openTasks: Tasks.tasks.filter(t => !t.done).length
    /** Launcher rows of MemryNote and Element, or -1 while not installed. */
    readonly property int memryRow: rowFor(idsOf("memrynote"))
    readonly property int elementRow: rowFor(idsOf("element"))
    /** Widget columns for the board's width. */
    readonly property int columns: board.width >= 1180 ? 3 : board.width >= 720 ? 2 : 1

    /** Launcher row of the first installed candidate, or -1. Reads count so it re-evaluates. */
    function rowFor(ids) {
        return (ids && ids.length && pd.launchers.count >= 0) ? pd.desk.launcherRow(ids) : -1;
    }

    /** Starts the application at a launcher row. */
    function launch(row) {
        if (row >= 0) {
            pd.launchers.requestNewInstance(pd.launchers.makeModelIndex(row));
        }
    }

    /** Desktop entry candidates of a Personal application by key. */
    function idsOf(key) {
        const a = pd.desk.personalApps.find(x => x.key === key);
        return a && a.ids ? a.ids : [];
    }

    /** Saves the Important list (at most 20 entries). */
    function writeImportant(list) {
        Plasmoid.configuration.important = JSON.stringify(list.slice(0, 20));
    }

    /** Adds an Important entry; returns true when it was kept. */
    function addImportant(text) {
        const clean = String(text).trim();
        if (clean.length === 0 || pd.important.length >= 20) {
            return false;
        }
        pd.writeImportant(pd.important.concat([{ id: Date.now().toString(36), text: clean.slice(0, 300),
                                                 created: new Date().toISOString() }]));
        return true;
    }

    /** Removes an Important entry by id. */
    function removeImportant(id) {
        pd.writeImportant(pd.important.filter(i => i.id !== id));
    }

    /** Plain text of a notification body (Plasma may send rich text). */
    function plain(text) {
        return String(text || "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
    }

    /** Greeting for the hour of the day. */
    function greeting() {
        const h = pd.desk.now.getHours();
        return h < 5 ? i18n("Good night") : h < 12 ? i18n("Good morning") : h < 18 ? i18n("Good afternoon") : i18n("Good evening");
    }

    NotificationManager.Notifications {
        id: generalNotes
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        blacklistedDesktopEntries: pd.elementEntries
        limit: 6
    }
    NotificationManager.Notifications {
        id: elementNotes
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        whitelistedDesktopEntries: pd.elementEntries
        limit: 6
    }

    /** A Personal widget: a glass card with an icon badge, a title, a muted subtitle and actions. */
    component Widget: Rectangle {
        id: w
        /** Title in the header. */
        property string title
        /** Muted text after the title. */
        property string subtitle: ""
        /** Theme icon of the header. */
        property string iconName
        /** Accent of the icon badge. */
        property color accent: Kirigami.Theme.highlightColor
        /** Body items. */
        default property alias content: wbody.data
        /** Items at the right of the header. */
        property alias actions: wactions.data

        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 1
        implicitHeight: wcol.implicitHeight + 28
        radius: 14
        color: Qt.alpha(Kirigami.Theme.backgroundColor, hov.hovered ? 0.66 : 0.56)
        border.color: Qt.alpha(Kirigami.Theme.textColor, hov.hovered ? 0.22 : 0.12)
        Behavior on color { ColorAnimation { duration: 160 } }
        HoverHandler { id: hov }

        ColumnLayout {
            id: wcol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
            spacing: 10
            RowLayout {
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 8
                    color: Qt.alpha(w.accent, 0.18)
                    Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: w.iconName }
                }
                PC3.Label { text: w.title; font.weight: Font.DemiBold; font.pixelSize: 14 }
                PC3.Label { text: w.subtitle; opacity: 0.55; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                RowLayout { id: wactions; spacing: 2 }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.08) }
            ColumnLayout { id: wbody; Layout.fillWidth: true; spacing: 6 }
        }
    }

    /** A muted line for empty or not-connected states. */
    component Muted: PC3.Label {
        Layout.fillWidth: true
        opacity: 0.55
        wrapMode: Text.WordWrap
    }

    /** One row of the sidebar: icon, name, and the application's state. */
    component AppRow: PC3.ItemDelegate {
        id: appRow
        required property var modelData
        /** Launcher row of the first installed candidate, or -1. */
        readonly property int row: pd.rowFor(modelData.ids)
        /** True when the entry can be used now. */
        readonly property bool usable: modelData.special === "today" || row >= 0
        /** The state shown at the right: a count, "Soon", "Not installed" or nothing. */
        readonly property string badge: modelData.special === "disabled" ? i18n("Soon")
            : modelData.special === "today" ? (pd.openTasks > 0 ? String(pd.openTasks) : "")
            : modelData.key === "element" && elementNotes.count > 0 ? String(elementNotes.count)
            : row < 0 ? i18n("Not installed") : ""
        Layout.fillWidth: true
        enabled: modelData.special !== "disabled"
        opacity: usable ? 1 : 0.5
        contentItem: RowLayout {
            spacing: 10
            Kirigami.Icon { source: appRow.modelData.icon; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
            PC3.Label { text: appRow.modelData.title; Layout.fillWidth: true; elide: Text.ElideRight }
            Rectangle {
                id: badgeBox
                /** True when the badge is a count. */
                readonly property bool isCount: /^\d+$/.test(appRow.badge)
                visible: appRow.badge.length > 0
                implicitWidth: badgeLabel.implicitWidth + 12
                implicitHeight: 18
                radius: 9
                color: isCount ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.08)
                PC3.Label {
                    id: badgeLabel
                    anchors.centerIn: parent
                    text: appRow.badge
                    font.pixelSize: 10
                    color: badgeBox.isCount ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                }
            }
        }
        PC3.ToolTip.text: modelData.special === "disabled" ? i18n("History: not available yet")
            : !usable ? i18n("%1 is not installed yet", modelData.title) : i18n("Open %1", modelData.title)
        PC3.ToolTip.visible: hovered
        onClicked: {
            if (modelData.special === "today") {
                pd.desk.openToday();
            } else {
                pd.launch(row);
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16

        // ── Sidebar: the Personal applications ───────────────────────────────────────────────
        Rectangle {
            id: sidebar
            Layout.preferredWidth: 248
            Layout.fillHeight: true
            radius: 16
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.72)
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 4

                RowLayout {
                    spacing: 10
                    Layout.bottomMargin: 6
                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 10
                        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.2)
                        Kirigami.Icon { anchors.centerIn: parent; width: 20; height: 20; source: "user-home" }
                    }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        PC3.Label { text: i18n("Personal"); font.weight: Font.Bold; font.pixelSize: 16 }
                        PC3.Label { text: i18n("Local only · this computer"); opacity: 0.55; font: Kirigami.Theme.smallFont }
                    }
                }

                PC3.Label {
                    text: i18n("APPS")
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.2
                    opacity: 0.5
                    Layout.topMargin: 6
                    Layout.leftMargin: 6
                }

                Repeater {
                    model: pd.desk.personalApps
                    delegate: AppRow {}
                }

                Item { Layout.fillHeight: true }

                // Glance: what needs attention today.
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: glance.implicitHeight + 20
                    radius: 10
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                    ColumnLayout {
                        id: glance
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        spacing: 4
                        PC3.Label { text: i18n("Today"); font.weight: Font.DemiBold }
                        PC3.Label { text: i18np("1 open task", "%1 open tasks", pd.openTasks); opacity: 0.75; font: Kirigami.Theme.smallFont }
                        PC3.Label { text: i18np("1 important item", "%1 important items", pd.important.length); opacity: 0.75; font: Kirigami.Theme.smallFont }
                        PC3.Label {
                            text: pd.desk.nextUp().length > 0 ? i18n("Next: %1", pd.desk.nextUp()) : i18n("Nothing else on the agenda")
                            opacity: 0.75
                            font: Kirigami.Theme.smallFont
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                PC3.Button {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    icon.name: "zeroai-logo"
                    text: i18n("Ask ZeroAI")
                    onClicked: pd.desk.openZero()
                }
            }
        }

        // ── Board: the widgets ───────────────────────────────────────────────────────────────
        Flickable {
            id: board
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: boardCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: boardCol
                width: board.width
                spacing: 14

                ColumnLayout {
                    spacing: 0
                    Layout.leftMargin: 4
                    PC3.Label { text: pd.greeting(); font.pixelSize: 24; font.weight: Font.Bold }
                    PC3.Label { text: Qt.formatDate(pd.desk.now, "dddd, MMMM d"); opacity: 0.6 }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: pd.columns
                    columnSpacing: 14
                    rowSpacing: 14

                    // Important: what the owner must not forget.
                    Widget {
                        title: i18n("Important")
                        subtitle: pd.important.length === 0 ? i18n("Nothing pinned") : i18np("1 item", "%1 items", pd.important.length)
                        iconName: "starred-symbolic"
                        accent: Kirigami.Theme.negativeTextColor
                        Muted { visible: pd.important.length === 0; text: i18n("Pin what you must not forget: a bill, a call, a document. Notifications can be pinned with ★.") }
                        Repeater {
                            model: pd.important
                            delegate: RowLayout {
                                id: imp
                                required property var modelData
                                Layout.fillWidth: true
                                Rectangle { Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: Kirigami.Theme.negativeTextColor }
                                PC3.Label { text: imp.modelData.text; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                                PC3.ToolButton {
                                    icon.name: "checkmark"
                                    display: PC3.AbstractButton.IconOnly
                                    text: i18n("Done")
                                    PC3.ToolTip.text: text
                                    PC3.ToolTip.visible: hovered
                                    onClicked: pd.removeImportant(imp.modelData.id)
                                }
                            }
                        }
                        PC3.TextField {
                            Layout.fillWidth: true
                            placeholderText: i18n("+ Pin something important…")
                            maximumLength: 300
                            enabled: pd.important.length < 20
                            onAccepted: if (pd.addImportant(text)) text = ""
                        }
                    }

                    // Agenda: the week and today's events.
                    Widget {
                        title: i18n("Agenda")
                        subtitle: !Agenda.available ? i18n("No calendar") : i18np("1 event today", "%1 events today", pd.desk.events.length)
                        iconName: "view-calendar-day"
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: 7
                                delegate: Rectangle {
                                    id: dayCell
                                    required property int index
                                    /** The day this cell shows, Monday first. */
                                    readonly property date day: new Date(pd.desk.now.getFullYear(), pd.desk.now.getMonth(),
                                                                         pd.desk.now.getDate() - ((pd.desk.now.getDay() + 6) % 7) + index)
                                    /** True for today. */
                                    readonly property bool today: day.toDateString() === pd.desk.now.toDateString()
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    radius: 8
                                    color: today ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.04)
                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 0
                                        PC3.Label { text: Qt.formatDate(dayCell.day, "ddd"); font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter
                                                    color: dayCell.today ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor; opacity: dayCell.today ? 1 : 0.6 }
                                        PC3.Label { text: dayCell.day.getDate(); font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter
                                                    color: dayCell.today ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                                    }
                                }
                            }
                        }
                        PC3.Label { visible: pd.desk.nextUp().length > 0; text: i18n("Next: %1", pd.desk.nextUp()); font.weight: Font.DemiBold; color: Kirigami.Theme.highlightColor; elide: Text.ElideRight; Layout.fillWidth: true }
                        Muted { visible: !Agenda.available || pd.desk.events.length === 0; text: !Agenda.available ? i18n("No calendar connected yet") : i18n("Nothing today") }
                        Repeater {
                            model: pd.desk.events
                            delegate: RowLayout {
                                id: ev
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8
                                PC3.Label {
                                    text: ev.modelData.allDay ? i18n("All day") : Qt.formatTime(ev.modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))
                                    font.family: "monospace"
                                    opacity: 0.7
                                    Layout.preferredWidth: 64
                                }
                                Rectangle { Layout.preferredWidth: 3; Layout.fillHeight: true; radius: 1.5; color: Kirigami.Theme.highlightColor }
                                PC3.Label { text: ev.modelData.title; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                        }
                    }

                    // Tasks: the same file as the Today hub.
                    Widget {
                        title: i18n("Tasks")
                        subtitle: !Tasks.available ? i18n("No tasks file") : i18np("1 open", "%1 open", pd.openTasks)
                        iconName: "view-task"
                        accent: Kirigami.Theme.positiveTextColor
                        Muted { visible: Tasks.tasks.length === 0; text: i18n("No tasks yet") }
                        Repeater {
                            model: Tasks.tasks
                            delegate: PC3.CheckBox {
                                required property var modelData
                                text: modelData.text
                                checked: modelData.done
                                opacity: modelData.done ? 0.55 : 1
                                enabled: !Tasks.readOnly
                                Layout.fillWidth: true
                                onToggled: pd.desk.toggleTask(modelData.id)
                            }
                        }
                        PC3.TextField {
                            Layout.fillWidth: true
                            placeholderText: i18n("+ Add task…")
                            maximumLength: 500
                            enabled: !Tasks.readOnly
                            onAccepted: if (pd.desk.addTask(text)) text = ""
                        }
                    }

                    // Notifications: everything except Element's messages.
                    Widget {
                        title: i18n("Notifications")
                        subtitle: generalNotes.count === 0 ? i18n("All clear") : i18np("1 alert", "%1 alerts", generalNotes.count)
                        iconName: "notifications"
                        accent: Kirigami.Theme.neutralTextColor
                        actions: PC3.ToolButton {
                            text: i18n("Clear")
                            enabled: generalNotes.count > 0
                            onClicked: generalNotes.clear(NotificationManager.Notifications.ClearExpired)
                        }
                        Muted { visible: generalNotes.count === 0; text: i18n("Nothing new") }
                        Repeater {
                            model: generalNotes
                            delegate: RowLayout {
                                id: note
                                required property var model
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    PC3.Label { text: note.model.summary || note.model.applicationName || ""; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    PC3.Label { visible: text.length > 0; text: pd.plain(note.model.body); opacity: 0.7; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                                PC3.ToolButton {
                                    text: "★"
                                    PC3.ToolTip.text: i18n("Pin as important")
                                    PC3.ToolTip.visible: hovered
                                    enabled: pd.important.length < 20
                                    onClicked: pd.addImportant(note.model.summary || "")
                                }
                                PC3.ToolButton {
                                    text: i18n("+Task")
                                    enabled: !Tasks.readOnly
                                    onClicked: pd.desk.addTask(note.model.summary || "")
                                }
                            }
                        }
                    }

                    // MemryNote: a quick note kept on this computer until MemryNote is packaged.
                    Widget {
                        title: i18n("MemryNote")
                        subtitle: pd.memryRow >= 0 ? i18n("Quick note") : i18n("Not connected yet")
                        iconName: "view-pim-notes"
                        accent: "#a78bfa"
                        PC3.TextArea {
                            id: memry
                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            wrapMode: TextEdit.Wrap
                            placeholderText: i18n("Write a thought, a list, a reminder…")
                            text: Plasmoid.configuration.memryNote
                            onTextChanged: memrySave.restart()
                            Timer { id: memrySave; interval: 800; onTriggered: Plasmoid.configuration.memryNote = memry.text }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Muted { text: i18n("Kept on this computer. Sync with MemryNote comes once it is packaged."); font: Kirigami.Theme.smallFont }
                            PC3.Button {
                                text: i18n("Open MemryNote")
                                enabled: pd.memryRow >= 0
                                onClicked: pd.launch(pd.memryRow)
                            }
                        }
                    }

                    // Element: Matrix messages, from Element's own notifications.
                    Widget {
                        title: i18n("Element")
                        subtitle: pd.elementRow < 0 ? i18n("Not installed") : elementNotes.count === 0 ? i18n("No new messages") : i18np("1 message", "%1 messages", elementNotes.count)
                        iconName: "im-user"
                        accent: "#0dbd8b"
                        Muted {
                            visible: elementNotes.count === 0
                            text: pd.elementRow < 0 ? i18n("Element is not installed yet. Its Matrix messages will appear here.") : i18n("No new messages")
                        }
                        Repeater {
                            model: elementNotes
                            delegate: RowLayout {
                                id: msg
                                required property var model
                                Layout.fillWidth: true
                                spacing: 8
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    radius: 14
                                    color: Qt.alpha("#0dbd8b", 0.25)
                                    PC3.Label { anchors.centerIn: parent; text: String(msg.model.summary || "?").charAt(0).toUpperCase(); font.weight: Font.Bold }
                                }
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    PC3.Label { text: msg.model.summary || ""; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    PC3.Label { text: pd.plain(msg.model.body); opacity: 0.7; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                            }
                        }
                        PC3.Button {
                            Layout.alignment: Qt.AlignRight
                            text: i18n("Open Element")
                            icon.name: "im-user"
                            enabled: pd.elementRow >= 0
                            onClicked: pd.launch(pd.elementRow)
                        }
                    }
                }

                Item { Layout.preferredHeight: 8 }
            }
        }

        // The right side stays free for Zero's avatar (zeroai-avatar, AG-118) on wide screens.
        Item { Layout.preferredWidth: pd.width >= 1500 ? 280 : 0 }
    }
}

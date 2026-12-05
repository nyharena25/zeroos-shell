// The Personal Space desktop (zeroos-spacedesk.md section 19, OS-257; compact layout of section 20.2).
// A sidebar on the left lists the Personal applications (Element, MemryNote, YT Music, Dolphin,
// browser, Tasks, History) with their state, a one-line glance at today and the Important list,
// which takes the rest of its height; the rest is a board of three columns that fill the whole
// height with no gap larger than 6 px: Agenda and Tasks, Notifications and Element, MemryNote.
// Every widget reads a real source or says it is not connected yet; nothing is sample data (OS-255).
// Tasks and agenda come from org.zeroos.files, as on the Today hub; notifications from Plasma's
// notification model, Element's own split out; the Important list and the MemryNote quick note are
// kept in the applet's own configuration (privacy class L, this computer only). No command is run
// (OS-64) and nothing is recorded (OS-220).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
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

    /** Gap between every block, as between tiled windows (OS-214). */
    readonly property int gap: 6
    /** Pixels between the desk's right edge and the screen's, beyond the gap. The applet is
     *  placed for Spaces that show the spine; on Personal the spine is hidden and the applet moves
     *  left, so the desk reaches out to the screen's right edge instead of leaving a strip. */
    property int reach: 0
    /** Pixels between the desk's bottom and the screen's, beyond the gap: the strip beside the
     *  dock. The sidebar and MemryNote run down into it; the two middle columns stop above the
     *  dock's private input, which floats over their width (OS-259). */
    property int reachDown: 0

    /** Recomputes reach and reachDown from where the desk sits on its screen. */
    function measure() {
        const left = pd.mapToGlobal(0, 0).x - pd.Screen.virtualX;
        pd.reach = Math.max(0, Math.round(pd.Screen.width - left - pd.width - pd.gap));
        const top = pd.mapToGlobal(0, 0).y - pd.Screen.virtualY;
        pd.reachDown = Math.max(0, Math.round(pd.Screen.height - top - pd.height - pd.gap));
    }

    onVisibleChanged: if (visible) Qt.callLater(pd.measure)
    onWidthChanged: Qt.callLater(pd.measure)
    Component.onCompleted: Qt.callLater(pd.measure)
    // Plasma moves the desk when the spine hides on Personal, after it is shown and without a
    // size change: measure again every second while the desk is shown.
    Timer { interval: 1000; running: pd.visible; repeat: true; onTriggered: pd.measure() }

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
        limit: 20
    }
    NotificationManager.Notifications {
        id: elementNotes
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        whitelistedDesktopEntries: pd.elementEntries
        limit: 20
    }

    /** A Personal widget: a glass card that takes its share of its column's height. */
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
        /** Body items; the one with Layout.fillHeight takes the free height. */
        default property alias content: wbody.data
        /** Items at the right of the header. */
        property alias actions: wactions.data

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: 1
        Layout.minimumHeight: 120
        radius: 12
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.62)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: pd.gap
            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 7
                    color: Qt.alpha(w.accent, 0.18)
                    Kirigami.Icon { anchors.centerIn: parent; width: 14; height: 14; source: w.iconName }
                }
                PC3.Label { text: w.title; font.weight: Font.DemiBold }
                PC3.Label { text: w.subtitle; opacity: 0.55; font: Kirigami.Theme.smallFont; elide: Text.ElideRight; Layout.fillWidth: true }
                RowLayout { id: wactions; spacing: 0 }
            }
            ColumnLayout { id: wbody; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4 }
        }
    }

    /** A muted line for empty or not-connected states. */
    component Muted: PC3.Label {
        Layout.fillWidth: true
        opacity: 0.55
        wrapMode: Text.WordWrap
    }

    /** A list that takes the free height of its widget and scrolls. */
    component FillList: ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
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
        topPadding: 4
        bottomPadding: 4
        enabled: modelData.special !== "disabled"
        opacity: usable ? 1 : 0.5
        contentItem: RowLayout {
            spacing: 8
            Kirigami.Icon { source: appRow.modelData.icon; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
            PC3.Label { text: appRow.modelData.title; Layout.fillWidth: true; elide: Text.ElideRight }
            Rectangle {
                id: badgeBox
                /** True when the badge is a count. */
                readonly property bool isCount: /^\d+$/.test(appRow.badge)
                visible: appRow.badge.length > 0
                implicitWidth: badgeLabel.implicitWidth + 10
                implicitHeight: 16
                radius: 8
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
        anchors.margins: pd.gap
        anchors.rightMargin: pd.gap - pd.reach
        anchors.bottomMargin: pd.gap - pd.reachDown
        spacing: pd.gap

        // ── Sidebar: the Personal applications, today, and the Important list ────────────────
        Rectangle {
            Layout.preferredWidth: 240
            Layout.fillHeight: true
            radius: 12
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.72)
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2

                RowLayout {
                    spacing: 8
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: 8
                        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.2)
                        Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: "user-home" }
                    }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        PC3.Label { text: pd.greeting(); font.weight: Font.Bold }
                        PC3.Label { text: Qt.formatDate(pd.desk.now, "ddd d MMM") + " · " + i18n("local only"); opacity: 0.55; font: Kirigami.Theme.smallFont }
                    }
                }

                Repeater {
                    model: pd.desk.personalApps
                    delegate: AppRow {}
                }

                // Glance: one line on what is next.
                PC3.Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: pd.desk.nextUp().length > 0 ? i18n("Next: %1", pd.desk.nextUp()) : i18n("Nothing else on the agenda today")
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                }

                // Important: what the owner must not forget, in the sidebar's free height.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: pd.gap
                    radius: 8
                    color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.07)
                    border.color: Qt.alpha(Kirigami.Theme.negativeTextColor, 0.25)
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4
                        RowLayout {
                            Kirigami.Icon { source: "starred-symbolic"; Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
                            PC3.Label { text: i18n("Important"); font.weight: Font.DemiBold; Layout.fillWidth: true }
                            PC3.Label { text: pd.important.length + "/20"; opacity: 0.55; font: Kirigami.Theme.smallFont }
                        }
                        Muted { visible: pd.important.length === 0; text: i18n("Pin a bill, a call, a document. Notifications pin with ★."); font: Kirigami.Theme.smallFont }
                        FillList {
                            model: pd.important
                            delegate: RowLayout {
                                id: imp
                                required property var modelData
                                width: ListView.view.width
                                spacing: 4
                                Rectangle { Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: 2.5; color: Kirigami.Theme.negativeTextColor }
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
                }

                PC3.Button {
                    Layout.fillWidth: true
                    Layout.topMargin: pd.gap
                    icon.name: "zeroai-logo"
                    text: i18n("Ask ZeroAI")
                    onClicked: pd.desk.openZero()
                }
            }
        }

        // ── Board: three columns that fill the height ────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            Layout.bottomMargin: pd.reachDown   // stop above the dock
            spacing: pd.gap

            // Agenda: the week and today's events.
            Widget {
                title: i18n("Agenda")
                subtitle: !Agenda.available ? i18n("No calendar") : i18np("1 event today", "%1 events today", pd.desk.events.length)
                iconName: "view-calendar-day"
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 3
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
                            Layout.preferredHeight: 36
                            radius: 6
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
                FillList {
                    model: pd.desk.events
                    delegate: RowLayout {
                        id: ev
                        required property var modelData
                        width: ListView.view.width
                        spacing: 6
                        PC3.Label {
                            text: ev.modelData.allDay ? i18n("All day") : Qt.formatTime(ev.modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))
                            font.family: "monospace"
                            opacity: 0.7
                            Layout.preferredWidth: 60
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
                FillList {
                    model: Tasks.tasks
                    delegate: PC3.CheckBox {
                        required property var modelData
                        width: ListView.view.width
                        text: modelData.text
                        checked: modelData.done
                        opacity: modelData.done ? 0.55 : 1
                        enabled: !Tasks.readOnly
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
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            Layout.bottomMargin: pd.reachDown   // stop above the dock
            spacing: pd.gap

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
                FillList {
                    model: generalNotes
                    delegate: RowLayout {
                        id: note
                        required property var model
                        width: ListView.view.width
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

            // Element: Matrix messages, from Element's own notifications.
            Widget {
                title: i18n("Element")
                subtitle: pd.elementRow < 0 ? i18n("Not installed") : elementNotes.count === 0 ? i18n("No new messages") : i18np("1 message", "%1 messages", elementNotes.count)
                iconName: "im-user"
                accent: "#0dbd8b"
                actions: PC3.ToolButton {
                    text: i18n("Open")
                    icon.name: "window-new"
                    enabled: pd.elementRow >= 0
                    onClicked: pd.launch(pd.elementRow)
                }
                Muted {
                    visible: elementNotes.count === 0
                    text: pd.elementRow < 0 ? i18n("Element is not installed yet. Its Matrix messages will appear here.") : i18n("No new messages")
                }
                FillList {
                    model: elementNotes
                    spacing: 6
                    delegate: RowLayout {
                        id: msg
                        required property var model
                        width: ListView.view.width
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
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
            }
        }

        // MemryNote: a quick note kept on this computer until MemryNote is packaged; full height.
        Widget {
            Layout.preferredWidth: 1
            title: i18n("MemryNote")
            subtitle: pd.memryRow >= 0 ? i18n("Quick note") : i18n("Not connected yet · kept on this computer")
            iconName: "view-pim-notes"
            accent: "#a78bfa"
            actions: PC3.ToolButton {
                text: i18n("Open")
                icon.name: "window-new"
                enabled: pd.memryRow >= 0
                onClicked: pd.launch(pd.memryRow)
            }
            PC3.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                PC3.TextArea {
                    id: memry
                    wrapMode: TextEdit.Wrap
                    placeholderText: i18n("Write a thought, a list, a reminder…")
                    text: Plasmoid.configuration.memryNote
                    onTextChanged: memrySave.restart()
                    Timer { id: memrySave; interval: 800; onTriggered: if (memry.text !== Plasmoid.configuration.memryNote) Plasmoid.configuration.memryNote = memry.text }
                }
            }
        }
    }
}

// ZeroOS Today hub (docs/os/components/zeroos-today.md version 1; OS-199, OS-205, OS-206, OS-229,
// OS-235 to OS-237). In the bar it is the clock and the notification bell (the second option of
// V-SH65: the clock lives inside this plasmoid, so a click opens Today without patching Plasma).
// The popup holds the Agenda (org.zeroos.files, from ~/.local/share/zeroos/agenda.ics), Tasks
// (org.zeroos.files, tasks.json shared with spacedesk), Notifications (Plasma's history, never an
// approval, SR-17) and Playing Music (any MPRIS player over D-Bus). The ZeroAI Active Task card
// shows its interface until the core reports tasks (P2); Weather and News show theirs until their
// sources are chosen (OS-254, earlier left out by OS-206). Meta+W opens it. No network,
// no command (OS-64).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.zeroos.files

PlasmoidItem {
    id: root

    /** The current time, refreshed every 10 s; drives the clock and the Agenda's next event. */
    property date now: new Date()
    /** Today's agenda occurrences, re-read when the popup opens and when the file changes. */
    property var events: []
    /** Bus name of the MPRIS player the Music card follows, or "" when none is running. */
    property string player: ""
    /** Width presets of the S, M and L buttons, in pixels (design section 1). */
    readonly property var widthPresets: ({ S: 400, M: 720, L: 1100 })
    /** Below this width the cards stack in one column (design section 1). */
    readonly property int oneColumnBelow: 600

    /** Re-reads today's agenda occurrences. */
    function reloadAgenda() {
        root.events = Agenda.eventsOn(new Date());
    }

    /** Index in events of the next timed occurrence that has not started, or -1. */
    function nextEventIndex() {
        for (let i = 0; i < root.events.length; ++i) {
            if (!root.events[i].allDay && root.events[i].start > root.now) {
                return i;
            }
        }
        return -1;
    }

    /** Writes the task list with one task's done flag flipped. */
    function toggleTask(id) {
        const list = Tasks.tasks.map(t => ({ id: t.id, text: t.text, created: t.created,
                                             done: t.id === id ? !t.done : t.done }));
        Tasks.write(list);
    }

    /** Appends a task with a new id; returns true when it was saved. */
    function addTask(text) {
        const clean = text.trim();
        if (clean.length === 0 || Tasks.readOnly) {
            return false;
        }
        const list = Tasks.tasks.map(t => ({ id: t.id, text: t.text, done: t.done, created: t.created }));
        list.push({ id: Date.now().toString(36), text: clean, done: false, created: new Date().toISOString() });
        return Tasks.write(list);
    }

    /** Looks for MPRIS players on the session bus and follows the first one found. */
    function findPlayer() {
        DBus.SessionBus.asyncCall({ service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus",
                                    iface: "org.freedesktop.DBus", member: "ListNames" }, function(reply) {
            const names = (reply && reply.value !== undefined ? reply.value : reply) || [];
            const found = names.filter(n => String(n).startsWith("org.mpris.MediaPlayer2."));
            root.player = found.length > 0 ? String(found[0]) : "";
        }, function(reply) {
            console.warn("today: ListNames failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Sends one MPRIS command (PlayPause, Next, Previous) to the followed player. */
    function playerCommand(member) {
        if (root.player.length === 0) {
            return;
        }
        DBus.SessionBus.asyncCall({ service: root.player, path: "/org/mpris/MediaPlayer2",
                                    iface: "org.mpris.MediaPlayer2.Player", member: member }, function() {
            mpris.updateAll();
        }, function(reply) {
            console.warn("today: " + member + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** The plain value of a D-Bus property from the QML D-Bus module, which wraps typed values. */
    function unwrap(v, fallback) {
        if (v === undefined || v === null) {
            return fallback;
        }
        return v.value !== undefined ? v.value : v;
    }

    /** One field of the player's metadata map (for example "xesam:title"), or fallback. */
    function meta(key, fallback) {
        const m = root.unwrap(mpris.properties.Metadata, {}) || {};
        const v = root.unwrap(m[key], fallback);
        return Array.isArray(v) ? v.join(", ") : (v === undefined ? fallback : v);
    }

    onExpandedChanged: if (root.expanded) { root.reloadAgenda(); root.findPlayer(); }
    Component.onCompleted: findPlayer()
    Connections {
        target: Agenda
        function onChanged() { root.reloadAgenda(); }
    }
    Timer { interval: 10000; running: true; repeat: true; onTriggered: root.now = new Date() }
    // Players do not announce their playback position; it is re-read while the popup is open.
    Timer {
        interval: 1000
        running: root.expanded && root.player.length > 0
        repeat: true
        onTriggered: mpris.updateAll()
    }

    NotificationManager.Notifications {
        id: notifications
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    DBus.Properties {
        id: mpris
        busType: DBus.BusType.Session
        service: root.player
        path: "/org/mpris/MediaPlayer2"
        iface: "org.mpris.MediaPlayer2.Player"
    }

    toolTipMainText: Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat))
    toolTipSubText: notifications.unreadNotificationsCount > 0
        ? i18np("1 unread notification", "%1 unread notifications", notifications.unreadNotificationsCount)
        : i18n("Click or Meta+W for Today")

    /** True in the dock panel, where the hub is the "Today" button (owner's design section 6). */
    readonly property bool inDock: Plasmoid.location === PlasmaCore.Types.BottomEdge
    /** Position of the current Space, 0 to 5, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** The dock's Today button hides on Personal (only the private input shows) and on Cloud. */
    readonly property bool hiddenHere: inDock && (spaceIndex === 4 || spaceIndex === 5)
    /** True while a process owns zeroai-session's bus name; the Active Task card is UI only until
     *  the core reports a task (P2). */
    readonly property bool zeroPresent: sessionWatcher.registered

    TaskManager.VirtualDesktopInfo { id: spaces }
    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.Session1"
    }

    compactRepresentation: MouseArea {
        visible: !root.hiddenHere
        Layout.minimumWidth: root.hiddenHere ? 0 : (root.inDock ? dockRow.implicitWidth : row.implicitWidth) + Kirigami.Units.largeSpacing
        Layout.maximumWidth: root.hiddenHere ? 0 : -1
        onClicked: root.expanded = !root.expanded
        RowLayout {   // in the dock: icon and "Today", with the unread mark
            id: dockRow
            visible: root.inDock
            anchors.centerIn: parent
            Kirigami.Icon {
                source: "view-calendar-day"
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Layout.preferredWidth
            }
            PC3.Label { text: i18n("Today") }
        }
        RowLayout {
            id: row
            visible: !root.inDock
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing
            PC3.Label {
                text: Qt.formatDate(root.now, "ddd, MMM d") + "  "
                      + Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
                font.features: { "tnum": 1 }
            }
            Item {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Kirigami.Icon { anchors.fill: parent; source: "notifications" }
                Rectangle {   // unread mark; never an approval (SR-17)
                    visible: notifications.unreadNotificationsCount > 0
                    anchors { right: parent.right; top: parent.top }
                    width: 6; height: 6; radius: 3
                    color: Kirigami.Theme.highlightColor
                }
            }
        }
    }

    /** A card of the hub: a title, optional header actions and its content. */
    component Card: Rectangle {
        id: card
        /** Title shown in the card's header. */
        property string title
        /** Grid columns the card spans out of 12 (design section 1). */
        property int span: 6
        /** Content items. */
        default property alias content: body.data
        /** Items placed at the right of the header. */
        property alias actions: actionRow.data
        Layout.columnSpan: grid.columns === 1 ? 1 : span
        Layout.fillWidth: true
        Layout.preferredWidth: span
        implicitHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
        ColumnLayout {
            id: column
            anchors { fill: parent; margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                Kirigami.Heading { level: 4; text: card.title; Layout.fillWidth: true }
                RowLayout { id: actionRow }
            }
            ColumnLayout { id: body; Layout.fillWidth: true; spacing: Kirigami.Units.smallSpacing }
        }
    }

    fullRepresentation: ColumnLayout {
        id: hub
        Layout.preferredWidth: Plasmoid.configuration.width
        Layout.minimumWidth: 340
        // As tall as its cards, up to the screen between the bar and the dock.
        Layout.preferredHeight: Math.min(grid.implicitHeight + Kirigami.Units.gridUnit * 3,
                                         Screen.desktopAvailableHeight - Kirigami.Units.gridUnit * 6)
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            Kirigami.Heading { level: 2; text: i18n("Today"); Layout.fillWidth: true }
            PC3.Label { text: Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat)); opacity: 0.7 }
            Repeater {
                model: ["S", "M", "L"]
                delegate: PC3.ToolButton {
                    required property string modelData
                    text: modelData
                    checkable: true
                    checked: Plasmoid.configuration.width === root.widthPresets[modelData]
                    onClicked: Plasmoid.configuration.width = root.widthPresets[modelData]
                    PC3.ToolTip.text: i18n("Width %1 px", root.widthPresets[modelData])
                    PC3.ToolTip.visible: hovered
                }
            }
        }

        PC3.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth

            GridLayout {
                id: grid
                width: parent.width
                columns: hub.width < root.oneColumnBelow ? 1 : 12
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.largeSpacing

                // Tier 1: ZeroAI Active Task, interface only until the core reports tasks (P2).
                Card {
                    title: i18n("ZeroAI Active Task")
                    span: 12
                    actions: [
                        PC3.ToolButton { icon.name: "media-playback-pause"; text: i18n("Pause"); enabled: false },
                        PC3.ToolButton { icon.name: "window-new"; text: i18n("Open"); enabled: false }
                    ]
                    PC3.Label {
                        text: root.zeroPresent ? i18n("No active task") : i18n("ZeroAI is not running yet")
                        opacity: 0.7
                    }
                    PC3.ProgressBar { Layout.fillWidth: true; from: 0; to: 1; value: 0; enabled: false }
                }

                // Tier 2: Agenda and Tasks.
                Card {
                    title: i18n("Agenda")
                    span: 6
                    PC3.Label {
                        visible: !Agenda.available
                        text: Agenda.error.length > 0 ? i18n("Calendar file could not be read")
                                                      : i18n("No calendar. Export your calendar to ~/.local/share/zeroos/agenda.ics")
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                        opacity: 0.7
                    }
                    PC3.Label {
                        visible: Agenda.available && root.events.length === 0
                        text: i18n("Nothing today")
                        opacity: 0.7
                    }
                    Repeater {
                        model: root.events
                        delegate: RowLayout {
                            id: ev
                            required property var modelData
                            required property int index
                            readonly property bool next: index === root.nextEventIndex()
                            Layout.fillWidth: true
                            Rectangle {
                                Layout.preferredWidth: 3
                                Layout.fillHeight: true
                                radius: 1.5
                                color: ev.next ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.25)
                            }
                            PC3.Label {
                                text: ev.modelData.allDay ? i18n("All day")
                                     : Qt.formatTime(ev.modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))
                                font.features: { "tnum": 1 }
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                                opacity: 0.8
                            }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                PC3.Label { text: ev.modelData.title; font.bold: ev.next; elide: Text.ElideRight; Layout.fillWidth: true }
                                PC3.Label {
                                    visible: ev.modelData.location.length > 0
                                    text: ev.modelData.location
                                    opacity: 0.6
                                    font: Kirigami.Theme.smallFont
                                }
                            }
                        }
                    }
                }

                Card {
                    title: i18n("Tasks")
                    span: 6
                    PC3.Label {
                        visible: Tasks.readOnly
                        text: i18n("Tasks file of another version: shown read only")
                        color: Kirigami.Theme.neutralTextColor
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: Tasks.tasks
                        delegate: PC3.CheckBox {
                            required property var modelData
                            text: modelData.text
                            checked: modelData.done
                            enabled: !Tasks.readOnly
                            Layout.fillWidth: true
                            onToggled: root.toggleTask(modelData.id)
                        }
                    }
                    PC3.TextField {
                        Layout.fillWidth: true
                        placeholderText: i18n("+ Add task…")
                        maximumLength: 500
                        enabled: !Tasks.readOnly
                        onAccepted: if (root.addTask(text)) text = ""
                    }
                    PC3.Label {
                        visible: Tasks.error.length > 0 && !Tasks.readOnly
                        text: i18n("Could not save the task")
                        color: Kirigami.Theme.negativeTextColor
                    }
                }

                // Tier 3: Notifications and Playing Music.
                Card {
                    title: i18n("Notifications")
                    span: 7
                    actions: PC3.ToolButton {
                        text: i18n("Clear")
                        enabled: notifications.count > 0
                        onClicked: notifications.clear(NotificationManager.Notifications.ClearExpired)
                    }
                    PC3.Label {
                        visible: notifications.count === 0
                        text: i18n("No notifications")
                        opacity: 0.7
                    }
                    Repeater {
                        model: notifications
                        delegate: RowLayout {
                            id: note
                            required property var model
                            required property int index
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                PC3.Label {
                                    text: (note.model.applicationName ? note.model.applicationName + " · " : "") + (note.model.summary || "")
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                PC3.Label {
                                    // Plasma wraps bodies in markup; the card shows plain text only.
                                    text: String(note.model.body || "").replace(/<[^>]*>/g, "").trim()
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                    opacity: 0.75
                                }
                            }
                            PC3.ToolButton {
                                icon.name: "window-close"
                                display: PC3.AbstractButton.IconOnly
                                text: i18n("Dismiss")
                                onClicked: notifications.close(notifications.index(note.index, 0))
                            }
                        }
                    }
                }

                Card {
                    title: i18n("Playing Music")
                    span: 5
                    PC3.Label {
                        visible: root.player.length === 0
                        text: i18n("Nothing playing")
                        opacity: 0.7
                    }
                    RowLayout {
                        visible: root.player.length > 0
                        Layout.fillWidth: true
                        Image {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                            Layout.preferredHeight: Layout.preferredWidth
                            source: root.meta("mpris:artUrl", "")
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            PC3.Label { text: root.meta("xesam:title", i18n("Unknown title")); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                            PC3.Label { text: root.meta("xesam:artist", ""); opacity: 0.7; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }
                    PC3.ProgressBar {
                        visible: root.player.length > 0
                        Layout.fillWidth: true
                        from: 0
                        to: Math.max(1, Number(root.meta("mpris:length", 1)))
                        value: Number(root.unwrap(mpris.properties.Position, 0))
                    }
                    RowLayout {
                        visible: root.player.length > 0
                        Layout.alignment: Qt.AlignHCenter
                        PC3.ToolButton { icon.name: "media-skip-backward"; onClicked: root.playerCommand("Previous") }
                        PC3.ToolButton {
                            icon.name: String(root.unwrap(mpris.properties.PlaybackStatus, "")) === "Playing" ? "media-playback-pause" : "media-playback-start"
                            onClicked: root.playerCommand("PlayPause")
                        }
                        PC3.ToolButton { icon.name: "media-skip-forward"; onClicked: root.playerCommand("Next") }
                    }
                }

                // Tier 4: Weather and News, interface only until their sources are chosen.
                Card {
                    title: i18n("Weather")
                    span: 5
                    RowLayout {
                        Kirigami.Icon { source: "weather-none-available"; Layout.preferredWidth: Kirigami.Units.iconSizes.medium; Layout.preferredHeight: Layout.preferredWidth }
                        Kirigami.Heading { level: 1; text: "—°" }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Repeater {
                            model: 3
                            delegate: ColumnLayout {
                                required property int index
                                Layout.fillWidth: true
                                PC3.Label { text: Qt.formatTime(new Date(root.now.getTime() + (index + 1) * 3600000), "HH:00"); opacity: 0.7; Layout.alignment: Qt.AlignHCenter }
                                PC3.Label { text: "—°"; Layout.alignment: Qt.AlignHCenter }
                            }
                        }
                    }
                    PC3.Label { text: i18n("No weather source connected yet"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                }
                Card {
                    title: i18n("News")
                    span: 7
                    Repeater {
                        model: 3
                        delegate: RowLayout {
                            required property int index
                            Layout.fillWidth: true
                            Rectangle { Layout.preferredWidth: 3; Layout.preferredHeight: Kirigami.Units.gridUnit; radius: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.2) }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Kirigami.Units.smallSpacing * 2; radius: 2; color: Qt.alpha(Kirigami.Theme.textColor, 0.08) }
                        }
                    }
                    PC3.Label { text: i18n("No news source connected yet"); opacity: 0.6; font: Kirigami.Theme.smallFont }
                }
            }
        }
    }
}

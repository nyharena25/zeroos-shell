// ZeroOS Today hub (docs/os/components/zeroos-today.md version 1; OS-199, OS-205, OS-206, OS-229,
// OS-235 to OS-237). In the top bar it is the clock and notification bell; in the bottom-left dock
// pill it is "• Today [W]". A click, Meta+W, or the bottom-left pill opens the Bento hub.
// The popup holds ZeroAI Active Task, Agenda (org.zeroos.files), Tasks (org.zeroos.files),
// Notifications (Plasma's history + Do Not Disturb mode, never an approval, SR-17), Playing Music
// (MPRIS over D-Bus), Weather, and News. No network, no command (OS-64).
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

    /** The current time, refreshed every 10 s; drives the clock, DND check and next event. */
    property date now: new Date()
    /** Today's agenda occurrences, re-read when the popup opens and when the file changes. */
    property var events: []
    /** Bus name of the MPRIS player the Music card follows, or "" when none is running. */
    property string player: ""
    /** Panel hiding mode last sent for the bottom-left Today pill. */
    property string sentDockHiding: ""
    /** Width presets of the S, M and L buttons, in pixels (design section 1). */
    readonly property var widthPresets: ({ S: 400, M: 720, L: 1100 })
    /** Below this width the cards stack in one column (design section 1). */
    readonly property int oneColumnBelow: 600
    /** True while Do Not Disturb notification mode is active. */
    readonly property bool dndActive: {
        const until = notificationSettings.notificationsInhibitedUntil;
        return until !== undefined && until !== null && !isNaN(until) && until > root.now;
    }

    /** Package URL of a crisp monochrome Today outline icon. */
    function todayIconUrl(name) {
        return Qt.resolvedUrl("../icons/today-" + name + ".svg");
    }

    /** Toggles Do Not Disturb notification mode and persists the setting. */
    function toggleDnd() {
        notificationSettings.notificationsInhibitedUntil = root.dndActive
            ? undefined : new Date(8640000000000000);
        notificationSettings.save();
    }

    /** Clears expired and active notifications from the hub. */
    function clearAllNotifications() {
        notifications.clear(NotificationManager.Notifications.ClearExpired);
        for (let i = notifications.count - 1; i >= 0; --i) {
            notifications.close(notifications.index(i, 0));
        }
    }

    /** Opens ZeroAI's overlay when the session daemon is running. */
    function openZero() {
        if (!root.zeroPresent) {
            return;
        }
        DBus.SessionBus.asyncCall({ service: "org.zeroos.zeroai.Session1",
                                    path: "/org/zeroos/zeroai/Intent",
                                    iface: "org.zeroos.zeroai.Intent1",
                                    member: "Ask",
                                    arguments: [""] }, function() {}, function() {});
    }

    /** Hides the bottom-left Today panel on Personal and Cloud, restores dodgewindows elsewhere. */
    function applyDockHiding() {
        if (!root.inDock) {
            return;
        }
        const idx = spaces.desktopIds.indexOf(spaces.currentDesktop);
        const mode = (idx === 4 || idx === 5) ? "autohide" : "dodgewindows";
        if (mode === root.sentDockHiding) {
            return;
        }
        root.sentDockHiding = mode;
        const script = mode === "autohide"
            ? 'panels().forEach(function(p){if(p.location=="bottom"&&p.widgets("org.zeroos.today").length){p.hiding="autohide"}})'
            : 'panels().forEach(function(p){if(p.location=="bottom"&&p.widgets("org.zeroos.today").length){p.hiding="dodgewindows"}})';
        DBus.SessionBus.asyncCall({ service: "org.kde.plasmashell", path: "/PlasmaShell",
                                    iface: "org.kde.PlasmaShell", member: "evaluateScript",
                                    arguments: [script] }, function() {}, function() {});
    }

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

    onExpandedChanged: if (root.expanded) {
        root.reloadAgenda();
        root.findPlayer();
        notifications.lastRead = new Date();
    }
    Component.onCompleted: {
        findPlayer();
        applyDockHiding();
    }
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
    NotificationManager.Settings { id: notificationSettings }

    DBus.Properties {
        id: mpris
        busType: DBus.BusType.Session
        service: root.player
        path: "/org/mpris/MediaPlayer2"
        iface: "org.mpris.MediaPlayer2.Player"
    }

    toolTipMainText: Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat))
    toolTipSubText: root.dndActive
        ? i18n("Do Not Disturb is active")
        : (notifications.unreadNotificationsCount > 0
           ? i18np("1 unread notification", "%1 unread notifications", notifications.unreadNotificationsCount)
           : i18n("Click or Meta+W for Today"))

    /** True in the dock panel, where the hub is the bottom-left "Today" pill (design section 6). */
    readonly property bool inDock: Plasmoid.location === PlasmaCore.Types.BottomEdge
    /** Position of the current Space, 0 to 5, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** The dock's Today button hides on Personal (only the private input shows) and on Cloud. */
    readonly property bool hiddenHere: inDock && (spaceIndex === 4 || spaceIndex === 5)
    /** True while a process owns zeroai-session's bus name; the Active Task card is UI only until
     *  the core reports a task (P2). */
    readonly property bool zeroPresent: sessionWatcher.registered

    TaskManager.VirtualDesktopInfo {
        id: spaces
        onCurrentDesktopChanged: root.applyDockHiding()
    }
    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.Session1"
    }

    compactRepresentation: MouseArea {
        visible: !root.hiddenHere
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Layout.minimumWidth: root.hiddenHere ? 0 : (root.inDock ? dockPill.implicitWidth : row.implicitWidth + Kirigami.Units.largeSpacing)
        Layout.maximumWidth: root.hiddenHere ? 0 : -1
        onClicked: root.expanded = !root.expanded

        // Bottom-left dock pill: "• Today [W]" with unread/DND dot state.
        Rectangle {
            id: dockPill
            visible: root.inDock
            anchors.centerIn: parent
            implicitWidth: dockRow.implicitWidth + 18
            implicitHeight: 32
            radius: 9
            color: root.expanded
                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                : (parent.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : Qt.alpha(Kirigami.Theme.backgroundColor, 0.48))
            border.width: 1
            border.color: root.expanded
                ? Kirigami.Theme.highlightColor
                : Qt.alpha(Kirigami.Theme.textColor, 0.14)
            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                id: dockRow
                anchors.centerIn: parent
                spacing: 7

                Rectangle {
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 3.5
                    color: root.dndActive
                        ? "#fbbf24"
                        : (notifications.unreadNotificationsCount > 0 ? "#34d399" : "#a78bfa")
                }

                PC3.Label {
                    text: i18n("Today")
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    visible: !root.dndActive && notifications.unreadNotificationsCount > 0
                    Layout.preferredWidth: unreadLbl.implicitWidth + 8
                    Layout.preferredHeight: 16
                    radius: 8
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.24)
                    PC3.Label {
                        id: unreadLbl
                        anchors.centerIn: parent
                        text: notifications.unreadNotificationsCount
                        font.pixelSize: 10
                        font.bold: true
                        color: Kirigami.Theme.highlightColor
                    }
                }

                Rectangle {
                    Layout.preferredWidth: kbdLbl.implicitWidth + 10
                    Layout.preferredHeight: 18
                    radius: 5
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                    PC3.Label {
                        id: kbdLbl
                        anchors.centerIn: parent
                        text: "W"
                        font.family: "monospace"
                        font.pixelSize: 10
                        opacity: 0.78
                    }
                }
            }
        }

        // Top status bar representation: date, time and notification bell.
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
                Kirigami.Icon {
                    anchors.fill: parent
                    source: root.todayIconUrl(root.dndActive ? "bell-off" : "bell")
                    isMask: true
                    color: root.dndActive ? "#fbbf24" : Kirigami.Theme.textColor
                    opacity: root.dndActive ? 0.85 : 0.9
                }
                Rectangle {   // unread mark; never an approval (SR-17)
                    visible: !root.dndActive && notifications.unreadNotificationsCount > 0
                    anchors { right: parent.right; top: parent.top }
                    width: 6; height: 6; radius: 3
                    color: Kirigami.Theme.highlightColor
                }
            }
        }
    }

    /** A card of the Bento hub: tracked uppercase label, monochrome icon, optional actions and body. */
    component Card: Rectangle {
        id: card
        /** Title shown in the card's header. */
        property string title
        /** Outline icon key in contents/icons/today-*.svg. */
        property string iconName: "spark"
        /** True for the full-width ZeroAI hero card. */
        property bool hero: false
        /** Grid columns the card spans out of 12 (design section 1). */
        property int span: 6
        /** Content items. */
        default property alias content: body.data
        /** Items placed at the right of the header. */
        property alias actions: actionRow.data
        Layout.columnSpan: grid.columns === 1 ? 1 : span
        Layout.fillWidth: true
        Layout.preferredWidth: span
        implicitHeight: column.implicitHeight + 24
        radius: 10
        color: card.hero
            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.11)
            : Qt.alpha(Kirigami.Theme.textColor, 0.04)
        border.width: 1
        border.color: card.hero
            ? Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
            : Qt.alpha(Kirigami.Theme.textColor, 0.10)

        ColumnLayout {
            id: column
            anchors { fill: parent; margins: 12 }
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Kirigami.Icon {
                    source: root.todayIconUrl(card.iconName)
                    isMask: true
                    color: Kirigami.Theme.highlightColor
                    Layout.preferredWidth: 13
                    Layout.preferredHeight: 13
                }
                PC3.Label {
                    text: card.title.toUpperCase()
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.7
                    opacity: 0.72
                    Layout.fillWidth: true
                }
                RowLayout { id: actionRow; spacing: 6 }
            }
            ColumnLayout { id: body; Layout.fillWidth: true; spacing: 6 }
        }
    }

    /** Compact rounded pill button for card headers and DND mode toggle. */
    component PillButton: Rectangle {
        id: pillBtn
        /** Button label. */
        property string text: ""
        /** Accent active state. */
        property bool active: false
        /** Warm amber tint (e.g. Do Not Disturb active). */
        property bool warning: false
        /** Emitted on click. */
        signal clicked()
        implicitWidth: pillLbl.implicitWidth + 14
        implicitHeight: 22
        radius: 6
        opacity: enabled ? 1.0 : 0.45
        color: pillBtn.warning
            ? Qt.rgba(0.984, 0.749, 0.141, 0.16)
            : (pillBtn.active
               ? Qt.alpha(Kirigami.Theme.highlightColor, 0.24)
               : (pillArea.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.10) : Qt.alpha(Kirigami.Theme.textColor, 0.05)))
        border.width: 1
        border.color: pillBtn.warning
            ? Qt.rgba(0.984, 0.749, 0.141, 0.45)
            : (pillBtn.active ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.12))
        PC3.Label {
            id: pillLbl
            anchors.centerIn: parent
            text: pillBtn.text
            font.pixelSize: 10
            font.weight: Font.DemiBold
            color: pillBtn.warning ? "#fde68a" : Kirigami.Theme.textColor
        }
        MouseArea {
            id: pillArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: pillBtn.enabled
            cursorShape: pillBtn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: pillBtn.clicked()
        }
    }

    fullRepresentation: ColumnLayout {
        id: hub
        Layout.preferredWidth: Plasmoid.configuration.width
        Layout.minimumWidth: 340
        // As tall as its cards, up to the screen between the bar and the dock.
        Layout.preferredHeight: Math.min(grid.implicitHeight + Kirigami.Units.gridUnit * 4,
                                         Screen.desktopAvailableHeight - Kirigami.Units.gridUnit * 6)
        spacing: 10

        // Hub header: "Today" + date on left; S/M/L width presets + close button on right.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                PC3.Label {
                    text: i18n("Today")
                    font.pixelSize: 14
                    font.bold: true
                }
                PC3.Label {
                    text: Qt.formatDate(root.now, "ddd, MMM d")
                    font.family: "monospace"
                    font.pixelSize: 11
                    opacity: 0.6
                    Layout.fillWidth: true
                }
                Rectangle {
                    implicitWidth: segRow.implicitWidth + 4
                    implicitHeight: 24
                    radius: 7
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
                    RowLayout {
                        id: segRow
                        anchors.centerIn: parent
                        spacing: 2
                        Repeater {
                            model: ["S", "M", "L"]
                            delegate: Rectangle {
                                id: szBtn
                                required property string modelData
                                readonly property bool selected: Plasmoid.configuration.width === root.widthPresets[modelData]
                                implicitWidth: 22
                                implicitHeight: 20
                                radius: 5
                                color: selected ? "#8b5cf6" : (szArea.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent")
                                PC3.Label {
                                    anchors.centerIn: parent
                                    text: szBtn.modelData
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: szBtn.selected ? "#ffffff" : Kirigami.Theme.textColor
                                    opacity: szBtn.selected ? 1.0 : 0.72
                                }
                                MouseArea {
                                    id: szArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Plasmoid.configuration.width = root.widthPresets[szBtn.modelData]
                                }
                                PC3.ToolTip.text: i18n("Width %1 px", root.widthPresets[szBtn.modelData])
                                PC3.ToolTip.visible: szArea.containsMouse
                            }
                        }
                    }
                }
                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 7
                    color: closeArea.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.10) : "transparent"
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 10; height: 10
                        source: root.todayIconUrl("close")
                        isMask: true
                        color: Kirigami.Theme.textColor
                        opacity: 0.75
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = false
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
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
                columnSpacing: 10
                rowSpacing: 10

                // Tier 1: ZeroAI Active Task, interface only until the core reports tasks (P2).
                Card {
                    title: i18n("ZeroAI Active Task")
                    iconName: "spark"
                    hero: true
                    span: 12
                    actions: [
                        Rectangle {
                            implicitWidth: statusPillLbl.implicitWidth + 14
                            implicitHeight: 20
                            radius: 6
                            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.20)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.42)
                            PC3.Label {
                                id: statusPillLbl
                                anchors.centerIn: parent
                                text: root.zeroPresent ? i18n("Standby") : i18n("Offline")
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: Kirigami.Theme.highlightColor
                            }
                        }
                    ]
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            PC3.Label {
                                text: root.zeroPresent ? i18n("No active task") : i18n("ZeroAI is not running yet")
                                font.pixelSize: 13
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            PC3.Label {
                                text: root.zeroPresent ? i18n("Local core ready · Worktree isolated") : i18n("Start ZeroAI daemon to track live tasks")
                                font.pixelSize: 11
                                opacity: 0.65
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        RowLayout {
                            spacing: 6
                            PillButton { text: i18n("Pause"); enabled: false }
                            Rectangle {
                                implicitWidth: openLbl.implicitWidth + 18
                                implicitHeight: 25
                                radius: 7
                                opacity: root.zeroPresent ? 1.0 : 0.45
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#8b5cf6" }
                                    GradientStop { position: 1.0; color: "#7c3aed" }
                                }
                                PC3.Label {
                                    id: openLbl
                                    anchors.centerIn: parent
                                    text: i18n("Open")
                                    color: "#ffffff"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: root.zeroPresent
                                    cursorShape: root.zeroPresent ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.openZero()
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 5
                            radius: 2.5
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
                            Rectangle {
                                width: 0
                                height: parent.height
                                radius: 2.5
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#8b5cf6" }
                                    GradientStop { position: 1.0; color: "#22d3ee" }
                                }
                            }
                        }
                        PC3.Label {
                            text: "—"
                            font.family: "monospace"
                            font.pixelSize: 11
                            opacity: 0.65
                        }
                    }
                }

                // Tier 2: Agenda and Tasks.
                Card {
                    title: i18n("Agenda")
                    iconName: "calendar"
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
                        delegate: Rectangle {
                            id: ev
                            required property var modelData
                            required property int index
                            readonly property bool next: index === root.nextEventIndex()
                            Layout.fillWidth: true
                            implicitHeight: evRow.implicitHeight + 12
                            radius: 7
                            color: ev.next
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                                : Qt.alpha(Kirigami.Theme.backgroundColor, 0.50)
                            border.width: 1
                            border.color: ev.next
                                ? Qt.alpha(Kirigami.Theme.highlightColor, 0.45)
                                : Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            RowLayout {
                                id: evRow
                                anchors { fill: parent; margins: 8; topMargin: 6; bottomMargin: 6 }
                                spacing: 8
                                PC3.Label {
                                    text: ev.modelData.allDay ? i18n("All day")
                                         : Qt.formatTime(ev.modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.features: { "tnum": 1 }
                                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3.6
                                    opacity: 0.85
                                }
                                Rectangle {
                                    Layout.preferredWidth: 3
                                    Layout.preferredHeight: 18
                                    radius: 1.5
                                    color: ev.next ? Kirigami.Theme.highlightColor : "#34d399"
                                }
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    PC3.Label {
                                        text: ev.modelData.title
                                        font.weight: Font.DemiBold
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    PC3.Label {
                                        visible: ev.modelData.location.length > 0
                                        text: ev.modelData.location
                                        opacity: 0.6
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }

                Card {
                    title: i18n("Tasks")
                    iconName: "tasks"
                    span: 6
                    actions: PC3.Label {
                        text: i18n("%1 open", Tasks.tasks.filter(t => !t.done).length)
                        font.family: "monospace"
                        font.pixelSize: 10
                        opacity: 0.65
                    }
                    PC3.Label {
                        visible: Tasks.readOnly
                        text: i18n("Tasks file of another version: shown read only")
                        color: Kirigami.Theme.neutralTextColor
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: Tasks.tasks
                        delegate: Rectangle {
                            id: taskCard
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: taskCheck.implicitHeight + 6
                            radius: 7
                            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.50)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            opacity: modelData.done ? 0.58 : 1.0
                            PC3.CheckBox {
                                id: taskCheck
                                anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                                text: taskCard.modelData.text
                                checked: taskCard.modelData.done
                                enabled: !Tasks.readOnly
                                font.strikeout: taskCard.modelData.done
                                onToggled: root.toggleTask(taskCard.modelData.id)
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        PC3.TextField {
                            id: taskInput
                            Layout.fillWidth: true
                            placeholderText: i18n("+ Add task…")
                            maximumLength: 500
                            enabled: !Tasks.readOnly
                            onAccepted: if (root.addTask(text)) text = ""
                        }
                        Rectangle {
                            implicitWidth: addLbl.implicitWidth + 18
                            implicitHeight: taskInput.implicitHeight
                            radius: 7
                            opacity: (!Tasks.readOnly && taskInput.text.trim().length > 0) ? 1.0 : 0.6
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#8b5cf6" }
                                GradientStop { position: 1.0; color: "#7c3aed" }
                            }
                            PC3.Label {
                                id: addLbl
                                anchors.centerIn: parent
                                text: i18n("Add")
                                color: "#ffffff"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !Tasks.readOnly
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.addTask(taskInput.text)) taskInput.text = ""
                            }
                        }
                    }
                    PC3.Label {
                        visible: Tasks.error.length > 0 && !Tasks.readOnly
                        text: i18n("Could not save the task")
                        color: Kirigami.Theme.negativeTextColor
                    }
                }

                // Tier 3: Notifications (with Do Not Disturb mode) and Playing Music.
                Card {
                    title: i18n("Notifications")
                    iconName: root.dndActive ? "bell-off" : "bell"
                    span: 7
                    actions: [
                        PillButton {
                            text: root.dndActive ? i18n("DND On") : i18n("Alerts On")
                            warning: root.dndActive
                            onClicked: root.toggleDnd()
                        },
                        PillButton {
                            visible: notifications.count > 0
                            text: i18n("Clear")
                            onClicked: root.clearAllNotifications()
                        },
                        PC3.Label {
                            visible: notifications.count === 0
                            text: i18n("All clear")
                            font.pixelSize: 10
                            color: "#34d399"
                        }
                    ]
                    PC3.Label {
                        visible: root.dndActive
                        text: i18n("Do Not Disturb is active — new popup alerts are held silently")
                        font.pixelSize: 11
                        color: "#fde68a"
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    PC3.Label {
                        visible: notifications.count === 0
                        text: i18n("No notifications")
                        opacity: 0.65
                    }
                    Repeater {
                        model: notifications
                        delegate: Rectangle {
                            id: note
                            required property var model
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: noteRow.implicitHeight + 12
                            radius: 7
                            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.50)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            RowLayout {
                                id: noteRow
                                anchors { fill: parent; margins: 8; topMargin: 6; bottomMargin: 6 }
                                spacing: 8
                                Rectangle {
                                    Layout.preferredWidth: 7
                                    Layout.preferredHeight: 7
                                    radius: 3.5
                                    color: note.model.urgency === NotificationManager.Notifications.CriticalUrgency
                                        ? "#f87171" : "#34d399"
                                }
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    PC3.Label {
                                        text: (note.model.applicationName ? note.model.applicationName + " · " : "") + (note.model.summary || "")
                                        font.bold: true
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    PC3.Label {
                                        // Plasma wraps bodies in markup; the card shows plain text only.
                                        text: String(note.model.body || "").replace(/<[^>]*>/g, "").trim()
                                        visible: text.length > 0
                                        textFormat: Text.PlainText
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.Wrap
                                        Layout.fillWidth: true
                                        opacity: 0.72
                                    }
                                }
                                Rectangle {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    radius: 11
                                    color: dismissArea.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.12) : Qt.alpha(Kirigami.Theme.textColor, 0.05)
                                    Kirigami.Icon {
                                        anchors.centerIn: parent
                                        width: 9; height: 9
                                        source: root.todayIconUrl("close")
                                        isMask: true
                                        color: Kirigami.Theme.textColor
                                        opacity: 0.75
                                    }
                                    MouseArea {
                                        id: dismissArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifications.close(notifications.index(note.index, 0))
                                    }
                                    PC3.ToolTip.text: i18n("Dismiss")
                                    PC3.ToolTip.visible: dismissArea.containsMouse
                                }
                            }
                        }
                    }
                }

                Card {
                    title: i18n("Playing Music")
                    iconName: "music"
                    span: 5
                    actions: PC3.Label {
                        readonly property bool isPlaying: root.player.length > 0 && String(root.unwrap(mpris.properties.PlaybackStatus, "")) === "Playing"
                        text: root.player.length === 0 ? i18n("Idle") : (isPlaying ? i18n("Playing") : i18n("Paused"))
                        font.pixelSize: 10
                        color: isPlaying ? "#34d399" : Kirigami.Theme.textColor
                        opacity: isPlaying ? 1.0 : 0.55
                    }
                    PC3.Label {
                        visible: root.player.length === 0
                        text: i18n("Nothing playing")
                        opacity: 0.7
                    }
                    RowLayout {
                        visible: root.player.length > 0
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 42
                            Layout.preferredHeight: 42
                            radius: 8
                            clip: true
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#8b5cf6" }
                                GradientStop { position: 1.0; color: "#22d3ee" }
                            }
                            PC3.Label {
                                anchors.centerIn: parent
                                text: "♪"
                                color: "#ffffff"
                                font.pixelSize: 16
                                visible: artImg.status !== Image.Ready
                            }
                            Image {
                                id: artImg
                                anchors.fill: parent
                                source: root.meta("mpris:artUrl", "")
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                            }
                        }
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            PC3.Label { text: root.meta("xesam:title", i18n("Unknown title")); font.bold: true; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                            PC3.Label { text: root.meta("xesam:artist", ""); opacity: 0.68; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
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
                        Layout.fillWidth: true
                        spacing: 6
                        PillButton { text: "⏮"; onClicked: root.playerCommand("Previous") }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 24
                            radius: 6
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#8b5cf6" }
                                GradientStop { position: 1.0; color: "#7c3aed" }
                            }
                            PC3.Label {
                                anchors.centerIn: parent
                                text: String(root.unwrap(mpris.properties.PlaybackStatus, "")) === "Playing"
                                    ? i18n("Pause") : i18n("Play")
                                color: "#ffffff"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.playerCommand("PlayPause")
                            }
                        }
                        PillButton { text: "⏭"; onClicked: root.playerCommand("Next") }
                    }
                }

                // Tier 4: Weather and News, interface only until their sources are chosen.
                Card {
                    title: i18n("Weather")
                    iconName: "sun"
                    span: 5
                    actions: PC3.Label { text: i18n("Local"); font.pixelSize: 10; opacity: 0.55 }
                    RowLayout {
                        Layout.fillWidth: true
                        PC3.Label { text: "—°"; font.pixelSize: 26; font.bold: true; Layout.fillWidth: true }
                        PC3.Label { text: i18n("Offline"); font.pixelSize: 11; opacity: 0.65 }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: 3
                            delegate: Rectangle {
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: fcCol.implicitHeight + 10
                                radius: 6
                                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.50)
                                border.width: 1
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                ColumnLayout {
                                    id: fcCol
                                    anchors.centerIn: parent
                                    spacing: 1
                                    PC3.Label { text: Qt.formatTime(new Date(root.now.getTime() + (index + 1) * 3600000), "HH:00"); opacity: 0.65; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                                    PC3.Label { text: "—°"; font.bold: true; font.pixelSize: 11; Layout.alignment: Qt.AlignHCenter }
                                }
                            }
                        }
                    }
                    PC3.Label { text: i18n("No weather source connected yet"); opacity: 0.58; font.pixelSize: 11 }
                }
                Card {
                    title: i18n("News")
                    iconName: "globe"
                    span: 7
                    actions: PC3.Label { text: i18n("Daily Brief"); font.pixelSize: 10; opacity: 0.55 }
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            radius: 7
                            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.46)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                        }
                    }
                    PC3.Label { text: i18n("No news source connected yet"); opacity: 0.58; font.pixelSize: 11 }
                }
            }
        }
    }
}

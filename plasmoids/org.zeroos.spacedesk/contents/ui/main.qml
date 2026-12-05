// ZeroOS Space desktops (docs/os/components/zeroos-spacedesk.md version 3; OS-205, OS-217 to OS-220,
// OS-232, OS-252, OS-255). One widget on the first display's desktop draws each Space's own content
// (Plasma's desktop belongs to a screen, not to a Space; V-SH90): on Home a living desktop, glass
// widgets the owner drags over Zero's 3D stage (ZeroStage.qml, GlassCard.qml; section 18), on Research the sensemaking desk (ResearchDesk.qml), on Personal a sidebar of its applications and a widget board (PersonalDesk.qml), and
// nothing on Development, Research and Creative. The right side stays free for the avatar
// (zeroai-avatar). Sensors are read only while Home is shown. Applications start through Plasma's
// task model; tasks, agenda and health come from org.zeroos.files. No command (OS-64); no activity
// is recorded (OS-220).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.ksysguard.sensors as Sensors
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.workspace.dbus as DBus
import org.zeroos.files

PlasmoidItem {
    id: root

    /** Index of the current Space, 0 to 5, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** What this Space shows: "home", "research", "personal", "cloud" or "none". */
    readonly property string mode: spaceIndex === 0 ? "home" : spaceIndex === 2 ? "research" : spaceIndex === 4 ? "personal" : spaceIndex === 5 ? "cloud" : "none"
    /** RAM currently used in GiB on Home. */
    readonly property real ramUsedGiB: (ramUsed.value || 0) / 1073741824
    /** True while a KRDC window is on the Cloud Space; the Connect card then hides (OS-252). */
    readonly property bool krdcOnCloud: {
        const cloudId = spaces.desktopIds[5];
        for (let i = 0; i < cloudWindows.count; ++i) {
            const idx = cloudWindows.makeModelIndex(i);
            const app = String(cloudWindows.data(idx, TaskManager.AbstractTasksModel.AppId) || "");
            const desks = cloudWindows.data(idx, TaskManager.AbstractTasksModel.VirtualDesktops) || [];
            if (app.indexOf("krdc") >= 0 && desks.indexOf(cloudId) >= 0) return true;
        }
        return false;
    }
    /** The current time, refreshed every 10 s while Home or Personal is shown. */
    property date now: new Date()
    /** Today's agenda occurrences (Home / Personal). */
    property var events: []
    /** Last 60 s of CPU, RAM and temperature, one sample every 2 s, in memory only (Home). */
    property var history: ({ cpu: [], ram: [], temp: [] })
    /** The Personal sidebar (PersonalDesk.qml, section 19): key, title, icon and desktop file
     *  candidates; the first installed candidate is launched, an entry with none installed is shown
     *  dimmed as "Not installed". "today" opens the Today hub; History stays disabled until its own
     *  design (OS-220). */
    readonly property var personalApps: [
        { key: "element", title: i18n("Element"), icon: "im-user", ids: ["im.riot.Riot.desktop", "element-desktop.desktop", "io.element.Element.desktop"] },
        { key: "memrynote", title: i18n("MemryNote"), icon: "view-pim-notes", ids: [] },
        { key: "ytmusic", title: i18n("YT Music"), icon: "media-default-album", ids: [] },
        { key: "dolphin", title: i18n("Dolphin"), icon: "system-file-manager", ids: ["org.kde.dolphin.desktop"] },
        { key: "browser", title: i18n("Browser"), icon: "internet-web-browser", ids: ["org.mozilla.firefox.desktop", "firefox.desktop"] },
        { key: "tasks", title: i18n("Tasks"), icon: "view-task", special: "today" },
        { key: "history", title: i18n("History"), icon: "view-history", special: "disabled" }
    ]

    /** Every Home widget (section 18.1): name, title, icon, monochrome outline icon key. */
    readonly property var widgetCatalog: [
        { name: "zeroos", title: "ZeroOS", icon: "zeroos-logo", wIcon: "home" },
        { name: "telemetry", title: i18n("System Telemetry"), icon: "speedometer", wIcon: "activity" },
        { name: "notifications", title: i18n("Notifications"), icon: "notifications", wIcon: "bell" },
        { name: "music", title: i18n("Music"), icon: "media-default-album", wIcon: "music" },
        { name: "events", title: i18n("Events"), icon: "view-calendar-day", wIcon: "calendar" },
        { name: "shortcuts", title: i18n("Shortcuts"), icon: "applications-all", wIcon: "grid" },
        { name: "notes", title: i18n("Notes"), icon: "note", wIcon: "note" },
        { name: "weather", title: i18n("Weather"), icon: "weather-few-clouds", wIcon: "sun" },
        { name: "news", title: i18n("News"), icon: "news-subscribe", wIcon: "globe" },
        { name: "aiusage", title: i18n("AI usage"), icon: "zeroai-logo", wIcon: "spark" },
        { name: "billing", title: i18n("Cloud billing"), icon: "wallet-open", wIcon: "wallet" }
    ]
    /** Space jump tiles inside the ZeroOS Home card. */
    readonly property var homeSpaceTiles: [
        { num: "02", desktop: 2, wIcon: "code" },
        { num: "03", desktop: 3, wIcon: "research" },
        { num: "04", desktop: 4, wIcon: "creative" },
        { num: "05", desktop: 5, wIcon: "personal" }
    ]
    /** Names of the widgets shown on Home, from the configuration. */
    readonly property var shownWidgets: String(Plasmoid.configuration.widgets).split(",").filter(n => n.length > 0)
    /** Saved widget positions: { name: [x, y] }. */
    readonly property var positions: {
        try { return JSON.parse(Plasmoid.configuration.positions || "{}"); } catch (e) { return {}; }
    }
    /** Name of the widget under the spotlight, or "". */
    property string spotlit: ""
    /** Tracks whether the active spotlight already triggered Zero's walk. */
    property string spotlitWalked: ""
    /** Applications of the Shortcuts widget: title, icon, desktop file candidates and their Space. */
    readonly property var shortcutApps: [
        { title: "Dolphin", icon: "system-file-manager", ids: ["org.kde.dolphin.desktop"], space: 1 },
        { title: i18n("Browser"), icon: "internet-web-browser", ids: ["org.mozilla.firefox.desktop", "firefox.desktop", "org.kde.falkon.desktop"], space: 1 },
        { title: "VS Code", icon: "com.visualstudio.code", ids: ["code.desktop", "com.visualstudio.code.desktop"], space: 2 },
        { title: "Konsole", icon: "utilities-terminal", ids: ["org.kde.konsole.desktop"], space: 2 },
        { title: "ONLYOFFICE", icon: "onlyoffice-desktopeditors", ids: ["org.onlyoffice.desktopeditors.desktop", "onlyoffice-desktopeditors.desktop"], space: 3 },
        { title: "Artcraft", icon: "applications-graphics", ids: ["ai.artcraft.app.desktop", "ArtCraft.desktop"], space: 4 },
        { title: "Element", icon: "im-user", ids: ["im.riot.Riot.desktop", "element-desktop.desktop"], space: 5 },
        { title: "KRDC", icon: "krdc", ids: ["org.kde.krdc.desktop"], space: 6 }
    ]
    /** Bus name of the MPRIS player the Music widget follows, or "". */
    property string player: ""
    /** Emitted when a spotlit card is ready so Zero walks under its horizontal centre. */
    signal spotlightWalk(real centerX)

    /** Package URL of a crisp monochrome widget outline icon. */
    function widgetIconUrl(name) {
        return Qt.resolvedUrl("../icons/w-" + name + ".svg");
    }

    /** Subtitle shown in a Home widget's header bar. */
    function widgetSubtitle(name) {
        switch (name) {
        case "zeroos": return Qt.formatDate(root.now, "ddd, MMM d");
        case "telemetry": return i18n("Live");
        case "notifications": return notifications.count === 0 ? i18n("All clear") : i18np("1 alert", "%1 alerts", notifications.count);
        case "music": return root.player.length > 0 ? i18n("MPRIS") : i18n("Idle");
        case "events": return i18n("Today");
        case "shortcuts": return i18n("Spaces");
        case "weather": return i18n("Local");
        case "news": return i18n("Daily Brief");
        case "notes": return i18n("Local");
        case "aiusage": return i18n("Today");
        case "billing": return i18n("This month");
        default: return "";
        }
    }

    /** Default place of the widget at position index in the shown list: stacked left column first,
     *  then additional columns of three. */
    function defaultPos(index) {
        if (index === 0) return [20, 20];
        if (index === 1) return [20, 404];
        const col = 1 + Math.floor((index - 2) / 3);
        const row = (index - 2) % 3;
        return [20 + col * 376, 20 + row * 236];
    }

    /** Saves a widget's position in the applet's configuration. */
    function savePos(name, x, y) {
        const p = Object.assign({}, root.positions);
        p[name] = [Math.round(x), Math.round(y)];
        Plasmoid.configuration.positions = JSON.stringify(p);
        console.log("zeroos-spacedesk: widget " + name + " at " + Math.round(x) + " " + Math.round(y));
    }

    /** Shows or hides a widget. */
    function toggleWidget(name) {
        const list = root.shownWidgets.slice();
        const i = list.indexOf(name);
        if (i >= 0) list.splice(i, 1); else list.push(name);
        Plasmoid.configuration.widgets = list.join(",");
    }

    /** Puts the spotlight on a widget for 6 s and sends Zero to it (section 18.2). */
    function spotlight(name) {
        if (root.widgetCatalog.every(w => w.name !== name)) {
            console.warn("spacedesk: no widget named " + name);
            return;
        }
        if (root.shownWidgets.indexOf(name) < 0) {
            root.toggleWidget(name);
        }
        root.spotlitWalked = "";
        root.spotlit = "";   // a repeated request walks her there again
        root.spotlit = name;
        spotlightTimer.restart();
        console.log("zeroos-spacedesk: spotlight " + name);
    }

    /** Walks Zero under the given card if not already walked for the current spotlight. */
    function walkToSpotlitCard(card) {
        if (!card || root.spotlit.length === 0 || root.spotlitWalked === root.spotlit) {
            return;
        }
        root.spotlitWalked = root.spotlit;
        console.log("zeroos-spacedesk: spotlit " + root.spotlit + " card at " + Math.round(card.x));
        root.spotlightWalk(card.x + card.width / 2);
    }

    /** Row of a launcher model for the first installed desktop file of ids, or -1. */
    function rowIn(model, ids) {
        for (const id of ids) {
            for (let i = 0; i < model.count; ++i) {
                const idx = model.makeModelIndex(i);
                if (String(model.data(idx, TaskManager.AbstractTasksModel.AppId) || "").length > 0
                    && String(model.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon)) === "applications:" + id) {
                    return i;
                }
            }
        }
        return -1;
    }

    /** Opens a Shortcuts application in its own Space: switch first, then start it. */
    function openInSpace(app) {
        root.kwinShortcut("Switch to Desktop " + app.space);
        const row = root.rowIn(homeLaunchers, app.ids);
        if (row >= 0) {
            homeLaunchers.requestNewInstance(homeLaunchers.makeModelIndex(row));
        }
    }

    /** Looks for MPRIS players on the session bus and follows the first one found. */
    function findPlayer() {
        DBus.SessionBus.asyncCall({ service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus",
                                    iface: "org.freedesktop.DBus", member: "ListNames" }, function(reply) {
            const names = (reply && reply.value !== undefined ? reply.value : reply) || [];
            const found = names.filter(n => String(n).startsWith("org.mpris.MediaPlayer2."));
            root.player = found.length > 0 ? String(found[0]) : "";
        }, function() {});
    }

    /** Sends one MPRIS command (PlayPause, Next, Previous) to the followed player. */
    function playerCommand(member) {
        if (root.player.length === 0) {
            return;
        }
        DBus.SessionBus.asyncCall({ service: root.player, path: "/org/mpris/MediaPlayer2",
                                    iface: "org.mpris.MediaPlayer2.Player", member: member },
                                  function() { mpris.updateAll(); }, function() {});
    }

    /** One field of the player's metadata (for example "xesam:title"), or fallback. */
    function meta(key, fallback) {
        const m = root.unwrap(mpris.properties.Metadata, {}) || {};
        const v = root.unwrap(m[key], fallback);
        return Array.isArray(v) ? v.join(", ") : (v === undefined ? fallback : v);
    }

    /** Invokes one of KWin's own shortcuts; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("spacedesk: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Opens ZeroAI Chat (`zeroai-app`) or falls back to Zero's Intent1.Ask if core session owns the bus. */
    function openZero() {
        if (zeroaiAppWatcher.registered) {
            DBus.SessionBus.asyncCall({ service: "org.zeroos.zeroai.App1", path: "/org/zeroos/zeroai/App1",
                                        iface: "org.zeroos.zeroai.App1", member: "ShowMode", arguments: ["chat"] },
                                      function() {}, function() {});
            return;
        }
        for (let i = 0; i < zeroaiLauncher.count; ++i) {
            const idx = zeroaiLauncher.makeModelIndex(i);
            if (!zeroaiLauncher.data(idx, TaskManager.AbstractTasksModel.IsWindow)) {
                continue;
            }
            const appId = String(zeroaiLauncher.data(idx, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            const url = String(zeroaiLauncher.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon) || "").toLowerCase();
            if (appId.indexOf("zeroai") >= 0 || url.indexOf("zeroai") >= 0) {
                zeroaiLauncher.requestActivate(idx);
                return;
            }
        }
        for (let i = 0; i < zeroaiLauncher.count; ++i) {
            const idx = zeroaiLauncher.makeModelIndex(i);
            if (zeroaiLauncher.data(idx, TaskManager.AbstractTasksModel.IsLauncher)
                && String(zeroaiLauncher.data(idx, TaskManager.AbstractTasksModel.AppId) || "").length > 0) {
                zeroaiLauncher.requestNewInstance(idx);
                return;
            }
        }
        if (sessionWatcher.registered) {
            DBus.SessionBus.asyncCall({ service: "org.zeroos.zeroai.Session1", path: "/org/zeroos/zeroai/Intent",
                                        iface: "org.zeroos.zeroai.Intent1", member: "Ask", arguments: [""] },
                                      function() {}, function() {});
        }
    }

    /** Opens the Today hub through Plasma's "activate widget" shortcut, as Meta+W does. */
    function openToday() {
        const script = 'var p=panels().filter(function(p){return p.location=="bottom"&&p.widgets("org.zeroos.today").length})[0];'
                     + 'var w=p?p.widgets("org.zeroos.today")[0]:null; print(w?w.id:"")';
        DBus.SessionBus.asyncCall({ service: "org.kde.plasmashell", path: "/PlasmaShell", iface: "org.kde.PlasmaShell",
                                    member: "evaluateScript", arguments: [script] }, function(reply) {
            const id = String(reply && reply.value !== undefined ? reply.value : reply).trim();
            if (id.length > 0) {
                DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/plasmashell",
                                            iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                            arguments: ["activate widget " + id] }, function() {}, function() {});
            }
        }, function() {});
    }

    /** Row of the launcher model for the first installed desktop file of ids, or -1. */
    function launcherRow(ids) {
        for (const id of ids) {
            for (let i = 0; i < launchers.count; ++i) {
                const idx = launchers.makeModelIndex(i);
                const url = String(launchers.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon));
                const appId = String(launchers.data(idx, TaskManager.AbstractTasksModel.AppId) || "");
                if (appId.length > 0 && url === "applications:" + id) {
                    return i;
                }
            }
        }
        return -1;
    }

    /** Row of KRDC's launcher in cloudWindows when KRDC is installed, or -1. */
    function krdcLauncherRow() {
        for (let i = 0; i < cloudWindows.count; ++i) {
            const idx = cloudWindows.makeModelIndex(i);
            if (cloudWindows.data(idx, TaskManager.AbstractTasksModel.IsLauncher)
                && String(cloudWindows.data(idx, TaskManager.AbstractTasksModel.AppId) || "").length > 0) {
                return i;
            }
        }
        return -1;
    }

    /** Appends one sample of each Home figure; keeps 30 samples (60 s). */
    function sample() {
        const h = root.history;
        const push = (list, v) => { list.push(v); if (list.length > 30) list.shift(); };
        push(h.cpu, cpu.value || 0);
        push(h.ram, ram.value || 0);
        push(h.temp, temp.value || 0);
        root.history = h;
        root.historyChanged();
    }

    /** Writes the task list with one task's done flag flipped. */
    function toggleTask(id) {
        Tasks.write(Tasks.tasks.map(t => ({ id: t.id, text: t.text, created: t.created,
                                            done: t.id === id ? !t.done : t.done })));
    }

    /** Appends a task with a new id; returns true when it was saved. */
    function addTask(text) {
        const clean = String(text).trim();
        if (clean.length === 0 || Tasks.readOnly) {
            return false;
        }
        const list = Tasks.tasks.map(t => ({ id: t.id, text: t.text, done: t.done, created: t.created }));
        list.push({ id: Date.now().toString(36), text: clean.slice(0, 500), done: false, created: new Date().toISOString() });
        return Tasks.write(list);
    }

    /** Text of the countdown to the next timed event today, or "". */
    function nextUp() {
        for (const e of root.events) {
            if (!e.allDay && e.start > root.now) {
                const mins = Math.round((e.start - root.now) / 60000);
                return mins >= 60 ? i18n("%1 in %2 h %3 min", e.title, Math.floor(mins / 60), mins % 60)
                                  : i18n("%1 in %2 min", e.title, mins);
            }
        }
        return "";
    }

    onSpaceIndexChanged: {
        // The mode is computed here, at call time: inside this handler the mode binding may
        // still hold the previous Space.
        const i = root.spaceIndex;
        const m = i === 0 ? "home" : i === 2 ? "research" : i === 4 ? "personal" : i === 5 ? "cloud" : "none";
        if (m === "personal" || m === "home") {
            root.events = Agenda.eventsOn(new Date());
        }
        if (m === "home") {
            root.findPlayer();
        }
        // One line per Space change, read by dev/tests/spacedesk.sh (V-SH90).
        console.log("zeroos-spacedesk: space " + (i + 1) + " shows " + m);
    }
    Connections {
        target: Agenda
        function onChanged() { if (root.mode === "personal" || root.mode === "home") root.events = Agenda.eventsOn(new Date()); }
    }
    // The spotlight key is set by ZeroAI through evaluateScript ("name@token", section 18.2).
    Connections {
        target: Plasmoid.configuration
        function onSpotlightChanged() {
            const name = String(Plasmoid.configuration.spotlight).split("@")[0];
            if (name.length > 0) root.spotlight(name);
        }
    }
    Timer { id: spotlightTimer; interval: 6000; onTriggered: { root.spotlit = ""; root.spotlitWalked = ""; } }
    Timer { interval: 10000; running: root.mode === "home"; repeat: true; onTriggered: { root.now = new Date(); root.findPlayer(); } }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: spaces }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: launchers
        activity: activities.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launchInPlace: false
        launcherList: root.personalApps.reduce((all, a) => all.concat((a.ids || []).map(id => "applications:" + id)), [])
    }
    // Launchers of the Shortcuts widget.
    TaskManager.TasksModel {
        id: homeLaunchers
        activity: activities.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launchInPlace: false
        launcherList: root.shortcutApps.reduce((all, a) => all.concat(a.ids.map(id => "applications:" + id)), [])
    }
    DBus.Properties {
        id: mpris
        busType: DBus.BusType.Session
        service: root.mode === "home" ? root.player : ""
        path: "/org/mpris/MediaPlayer2"
        iface: "org.mpris.MediaPlayer2.Player"
    }
    // Windows of every Space, to see whether KRDC sits on Cloud; and KRDC's launcher.
    TaskManager.TasksModel {
        id: cloudWindows
        activity: activities.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launcherList: ["applications:org.kde.krdc.desktop"]
    }
    DBus.Properties {
        id: zeroStatus
        busType: DBus.BusType.Session
        // Only on Cloud and only while the core owns its name (an absent name logs an error).
        service: root.mode === "cloud" && sessionWatcher.registered ? "org.zeroos.zeroai.Session1" : ""
        path: "/org/zeroos/zeroai/Status"
        iface: "org.zeroos.zeroai.Status1"
    }
    NotificationManager.Notifications {
        id: notifications
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        limit: 5
    }
    // Sensors are read only while Home is shown (design section 5).
    Sensors.Sensor { id: cpu; sensorId: root.mode === "home" ? "cpu/all/usage" : ""; updateRateLimit: 2000 }
    Sensors.Sensor { id: ram; sensorId: root.mode === "home" ? "memory/physical/usedPercent" : ""; updateRateLimit: 2000 }
    Sensors.Sensor { id: ramUsed; sensorId: root.mode === "home" ? "memory/physical/used" : ""; updateRateLimit: 2000 }
    Sensors.Sensor { id: temp; sensorId: root.mode === "home" ? "cpu/all/maximumTemperature" : ""; updateRateLimit: 2000 }
    DBus.Properties {
        id: gpu
        busType: DBus.BusType.Session
        service: root.mode === "home" ? "org.zeroos.GpuStatus1" : ""
        path: "/org/zeroos/GpuStatus"
        iface: "org.zeroos.GpuStatus1"
    }
    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.Session1"
    }
    DBus.DBusServiceWatcher {
        id: zeroaiAppWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.App1"
    }
    TaskManager.TasksModel {
        id: zeroaiLauncher
        filterByVirtualDesktop: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launchInPlace: false
        launcherList: ["applications:org.zeroos.zeroai.app.desktop"]
    }
    Timer { interval: 2000; running: root.mode === "home"; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }
    Timer { interval: 10000; running: root.mode === "personal"; repeat: true; onTriggered: root.now = new Date() }

    /** The plain value of a D-Bus property from the QML D-Bus module, which wraps typed values. */
    function unwrap(v, fallback) {
        if (v === undefined || v === null) {
            return fallback;
        }
        return v.value !== undefined ? v.value : v;
    }

    /** A card styled like a ZeroOS window: a 34 px title bar and a body (OS-219). */
    component WindowCard: Rectangle {
        id: wc
        /** Title shown in the card's title bar. */
        property string title
        /** Icon in the title bar. */
        property string iconName: "zeroos-logo"
        /** Body items. */
        default property alias content: body.data
        implicitHeight: 34 + body.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: 10
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        RowLayout {
            id: titleBar
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10 }
            height: 34
            Kirigami.Icon { source: wc.iconName; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
            PC3.Label { text: wc.title; font.bold: true; Layout.fillWidth: true }
        }
        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: titleBar.bottom; margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.smallSpacing
        }
    }

    /** One telemetry row matching the template: label, 60 s area sparkline, gradient bar, value. */
    component TelemetryRow: RowLayout {
        id: tr
        /** Name, for example "CPU". */
        property string label
        /** Value text. */
        property string value
        /** Bar fill, 0 to 1. */
        property real fraction: 0
        /** Samples for the line, oldest first. */
        property var samples: []
        /** Value at the top of the line. */
        property real maximum: 100
        /** Sparkline stroke and translucent area fill colour. */
        property color accentColor: "#a78bfa"
        /** Left colour of the horizontal meter gradient. */
        property color barStartColor: "#8b5cf6"
        /** Right colour of the horizontal meter gradient. */
        property color barEndColor: "#22d3ee"
        /** Text colour for the numeric readout. */
        property color valueColor: Kirigami.Theme.textColor
        Layout.fillWidth: true
        spacing: 10

        PC3.Label {
            text: tr.label
            font.pixelSize: 11
            opacity: 0.65
            Layout.preferredWidth: 42
        }

        Canvas {
            id: line
            Layout.preferredWidth: 52
            Layout.preferredHeight: 16
            Connections { target: root; function onHistoryChanged() { line.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d");
                const s = tr.samples || [];
                ctx.reset();
                if (s.length < 2) return;
                const pts = s.map((v, i) => ({
                    x: (30 - s.length + i) * (width - 1) / 29,
                    y: height - 1.5 - Math.max(0, Math.min(1, v / tr.maximum)) * (height - 3)
                }));
                ctx.beginPath();
                ctx.moveTo(pts[0].x, height);
                pts.forEach(p => ctx.lineTo(p.x, p.y));
                ctx.lineTo(pts[pts.length - 1].x, height);
                ctx.closePath();
                const grad = ctx.createLinearGradient(0, 0, 0, height);
                grad.addColorStop(0, Qt.alpha(tr.accentColor, 0.28));
                grad.addColorStop(1, Qt.alpha(tr.accentColor, 0.0));
                ctx.fillStyle = grad;
                ctx.fill();

                ctx.strokeStyle = tr.accentColor;
                ctx.lineWidth = 1.4;
                ctx.beginPath();
                pts.forEach((p, i) => { if (i) ctx.lineTo(p.x, p.y); else ctx.moveTo(p.x, p.y); });
                ctx.stroke();
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            radius: 3
            color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, tr.fraction))
                height: parent.height
                radius: 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: tr.barStartColor }
                    GradientStop { position: 1.0; color: tr.barEndColor }
                }
            }
        }

        PC3.Label {
            text: tr.value
            font.family: "monospace"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            color: tr.valueColor
            Layout.preferredWidth: 52
            horizontalAlignment: Text.AlignRight
        }
    }

    fullRepresentation: Item {
        id: desk
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20

        // Home: Zero's 3D stage under semi-transparent glass widgets the owner drags (section 18, OS-255).
        Item {
            id: home
            anchors.fill: parent
            visible: root.mode === "home"

            // Zero walks to the floor under the spotlit widget (section 18.2).
            Connections {
                target: root
                function onSpotlitChanged() {
                    const card = root.spotlit.length > 0 ? cardRepeater.cardFor(root.spotlit) : null;
                    root.walkToSpotlitCard(card);
                }
                function onSpotlightWalk(cx) {
                    stage.walkUnder(cx);
                }
            }

            ZeroStage {
                id: stage
                anchors.fill: parent
                active: root.mode === "home"
                roam: Plasmoid.configuration.roam
                mini: Plasmoid.configuration.mini
            }

            Repeater {
                id: cardRepeater
                /** The card of a widget, or null. */
                function cardFor(name) {
                    for (let i = 0; i < count; ++i) {
                        const c = itemAt(i);
                        if (c && c.name === name) return c;
                    }
                    return null;
                }
                onItemAdded: (idx, item) => {
                    if (item && item.name === root.spotlit) {
                        root.walkToSpotlitCard(item);
                    }
                }
                model: root.widgetCatalog.filter(w => root.shownWidgets.indexOf(w.name) >= 0)
                delegate: GlassCard {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var saved: root.positions[modelData.name] || root.defaultPos(index)
                    name: modelData.name
                    title: modelData.title
                    subtitle: root.widgetSubtitle(modelData.name)
                    iconName: modelData.icon
                    iconSource: root.widgetIconUrl(modelData.wIcon)
                    spotlit: root.spotlit === modelData.name
                    x: Math.min(saved[0], Math.max(0, home.width - width))
                    y: Math.min(saved[1], Math.max(0, home.height - height))
                    onMoved: (nx, ny) => root.savePos(card.name, nx, ny)
                    onClosed: root.toggleWidget(card.name)
                    Loader {
                        Layout.fillWidth: true
                        sourceComponent: ({ zeroos: zeroosW, telemetry: telemetryW, notifications: notificationsW,
                                            music: musicW, events: eventsW, shortcuts: shortcutsW, notes: notesW,
                                            weather: weatherW, news: newsW, aiusage: aiusageW, billing: billingW })[card.name] || null
                    }
                }
            }

            // Control strip, bottom right (section 18.2).
            Rectangle {
                anchors { right: parent.right; bottom: parent.bottom; margins: 14 }
                width: strip.implicitWidth + 20
                height: 34
                radius: 11
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.56)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                z: 200
                RowLayout {
                    id: strip
                    anchors.centerIn: parent
                    spacing: 4
                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 3.5
                        color: stage.walking ? "#a78bfa" : "#34d399"
                    }
                    PC3.Label {
                        text: "Zero · " + stage.stateText
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        Layout.rightMargin: 4
                    }
                    PC3.ToolButton {
                        text: Plasmoid.configuration.roam ? i18n("Pause Roam") : i18n("Roam")
                        icon.name: Plasmoid.configuration.roam ? "media-playback-pause" : "media-playback-start"
                        font.pixelSize: 11
                        onClicked: Plasmoid.configuration.roam = !Plasmoid.configuration.roam
                    }
                    PC3.ToolButton {
                        text: i18n("Center")
                        icon.name: "zoom-fit-best"
                        font.pixelSize: 11
                        onClicked: stage.center()
                    }
                    PC3.ToolButton {
                        text: i18n("Mini")
                        icon.name: "zoom-out"
                        font.pixelSize: 11
                        checkable: true
                        checked: Plasmoid.configuration.mini
                        onClicked: Plasmoid.configuration.mini = checked
                    }
                    PC3.ToolButton {
                        id: addButton
                        text: i18n("Widgets")
                        icon.name: "list-add"
                        font.pixelSize: 11
                        onClicked: widgetMenu.popup(addButton, 0, -widgetMenu.implicitHeight)
                    }
                }
                PC3.Menu {
                    id: widgetMenu
                    Repeater {
                        model: root.widgetCatalog
                        delegate: PC3.MenuItem {
                            required property var modelData
                            text: modelData.title
                            checkable: true
                            checked: root.shownWidgets.indexOf(modelData.name) >= 0
                            onTriggered: root.toggleWidget(modelData.name)
                        }
                    }
                }
            }

            // ---- Widget contents ----
            Component {
                id: zeroosW
                ColumnLayout {
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            PC3.Label {
                                text: i18n("ZeroOS Ready")
                                font.pixelSize: 16
                                font.bold: true
                            }
                            PC3.Label {
                                text: sessionWatcher.registered
                                    ? i18n("Local core · active")
                                    : i18n("Local core · standby")
                                font.pixelSize: 11
                                opacity: 0.6
                            }
                        }
                        Rectangle {
                            implicitWidth: zeroBtnRow.implicitWidth + 22
                            implicitHeight: 30
                            radius: 8
                            opacity: sessionWatcher.registered ? (zeroBtnArea.containsMouse ? 1.0 : 0.94) : 0.68
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#8b5cf6" }
                                GradientStop { position: 1.0; color: "#7c3aed" }
                            }
                            RowLayout {
                                id: zeroBtnRow
                                anchors.centerIn: parent
                                spacing: 6
                                Kirigami.Icon {
                                    source: root.widgetIconUrl("spark")
                                    isMask: true
                                    color: "#ffffff"
                                    Layout.preferredWidth: 13
                                    Layout.preferredHeight: 13
                                }
                                PC3.Label {
                                    text: "ZeroAI"
                                    color: "#ffffff"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }
                            MouseArea {
                                id: zeroBtnArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: sessionWatcher.registered ? Qt.PointingHandCursor : Qt.ArrowCursor
                                enabled: sessionWatcher.registered
                                onClicked: root.openZero()
                            }
                            PC3.ToolTip.visible: zeroBtnArea.containsMouse && !sessionWatcher.registered
                            PC3.ToolTip.text: i18n("ZeroAI is not running yet")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: Tasks.tasks.filter(t => !t.done).slice(0, 3)
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 34
                                radius: 8
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                                border.width: 1
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
                                RowLayout {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    spacing: 8
                                    PC3.Label {
                                        text: modelData.text
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    PC3.Label {
                                        text: i18n("Task")
                                        font.pixelSize: 11
                                        color: Kirigami.Theme.highlightColor
                                        opacity: 0.85
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: Tasks.tasks.filter(t => !t.done).length === 0
                            Layout.fillWidth: true
                            implicitHeight: 34
                            radius: 8
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                            border.width: 1
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                PC3.Label {
                                    text: i18n("No open tasks")
                                    font.pixelSize: 12
                                    opacity: 0.62
                                    Layout.fillWidth: true
                                }
                                PC3.Label {
                                    text: i18n("Today")
                                    font.pixelSize: 11
                                    color: Kirigami.Theme.highlightColor
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openToday()
                                    }
                                }
                            }
                        }
                    }

                    GridLayout {
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        Layout.fillWidth: true
                        Repeater {
                            model: root.homeSpaceTiles
                            delegate: Rectangle {
                                id: spaceTile
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 54
                                radius: 10
                                color: tileArea.containsMouse
                                    ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                                    : Qt.alpha(Kirigami.Theme.textColor, 0.04)
                                border.width: 1
                                border.color: tileArea.containsMouse
                                    ? Kirigami.Theme.highlightColor
                                    : Qt.alpha(Kirigami.Theme.textColor, 0.09)
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                                    spacing: 10
                                    Kirigami.Icon {
                                        source: root.widgetIconUrl(spaceTile.modelData.wIcon)
                                        isMask: true
                                        color: Kirigami.Theme.highlightColor
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        PC3.Label {
                                            text: spaces.desktopNames[spaceTile.modelData.desktop - 1] || ""
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        PC3.Label {
                                            text: spaceTile.modelData.num
                                            font.family: "monospace"
                                            font.pixelSize: 10
                                            opacity: 0.55
                                        }
                                    }
                                }
                                MouseArea {
                                    id: tileArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.kwinShortcut("Switch to Desktop " + spaceTile.modelData.desktop)
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: telemetryW
                ColumnLayout {
                    spacing: 10
                    TelemetryRow {
                        label: "CPU"
                        value: Math.round(cpu.value || 0) + "%"
                        fraction: (cpu.value || 0) / 100
                        samples: root.history.cpu
                        accentColor: "#a78bfa"
                        barStartColor: "#8b5cf6"
                        barEndColor: "#22d3ee"
                    }
                    TelemetryRow {
                        label: "RAM"
                        value: root.ramUsedGiB > 0 ? root.ramUsedGiB.toFixed(1) + "G" : Math.round(ram.value || 0) + "%"
                        fraction: (ram.value || 0) / 100
                        samples: root.history.ram
                        accentColor: "#c084fc"
                        barStartColor: "#8b5cf6"
                        barEndColor: "#22d3ee"
                    }
                    TelemetryRow {
                        /** The GPU helper's state. */
                        readonly property string gpuState: String(root.unwrap(gpu.properties.State, "unknown"))
                        label: "GPU"
                        value: gpuState === "active" ? root.unwrap(gpu.properties.UtilizationPercent, 0) + "%"
                             : gpuState === "asleep" ? "D3cold" : "—"
                        fraction: gpuState === "active" ? root.unwrap(gpu.properties.UtilizationPercent, 0) / 100 : 0.03
                        accentColor: gpuState === "active" ? "#22d3ee" : "#34d399"
                        barStartColor: gpuState === "active" ? "#8b5cf6" : "#34d399"
                        barEndColor: gpuState === "active" ? "#22d3ee" : "#34d399"
                        valueColor: gpuState === "asleep" ? "#34d399" : (gpuState === "active" ? "#67e8f9" : Kirigami.Theme.textColor)
                    }
                    TelemetryRow {
                        readonly property bool warm: (temp.value || 0) >= 75
                        label: "TEMP"
                        value: temp.value ? Math.round(temp.value) + "°C" : "—"
                        fraction: (temp.value || 0) / 100
                        samples: root.history.temp
                        accentColor: warm ? "#fbbf24" : "#22d3ee"
                        barStartColor: "#22d3ee"
                        barEndColor: warm ? "#fbbf24" : "#38bdf8"
                        valueColor: temp.value ? (warm ? "#fbbf24" : "#67e8f9") : Kirigami.Theme.textColor
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 6
                            Layout.preferredHeight: 6
                            radius: 3
                            color: Health.available ? "#34d399" : Qt.alpha(Kirigami.Theme.textColor, 0.4)
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            opacity: 0.65
                            font.pixelSize: 11
                            text: Health.available
                                  ? i18n("Health %1 · Root %2%",
                                         String(Health.report.status !== undefined ? Health.report.status : i18n("ok")),
                                         String(Health.report.root_used_pct !== undefined ? Health.report.root_used_pct : "—"))
                                  : i18n("Health report · standby")
                        }
                    }
                }
            }
            // Every widget below follows the ZeroOS card (OS-259): a WHero headline with its accent
            // action, then WTile rows. Values without a source say so; nothing is sample data (OS-255).
            Component {
                id: notificationsW
                ColumnLayout {
                    spacing: 8
                    WHero {
                        title: notifications.count === 0 ? i18n("All clear") : i18np("1 notification", "%1 notifications", notifications.count)
                        subtitle: notifications.count === 0 ? i18n("Nothing waiting for you") : i18n("Newest first")
                        action: i18n("Clear")
                        actionIcon: root.widgetIconUrl("close")
                        actionEnabled: notifications.count > 0
                        disabledTip: i18n("Nothing to clear")
                        onTriggered: notifications.clear(NotificationManager.Notifications.ClearExpired)
                    }
                    WTile {
                        visible: notifications.count === 0
                        clickable: true
                        onClicked: root.openToday()
                        PC3.Label { text: i18n("No new notifications"); font.pixelSize: 12; opacity: 0.62; Layout.fillWidth: true }
                        PC3.Label { text: i18n("Today"); font.pixelSize: 11; color: Kirigami.Theme.highlightColor }
                    }
                    Repeater {
                        model: notifications
                        delegate: WTile {
                            id: hnote
                            required property var model
                            required property int index
                            visible: index < 4
                            Rectangle { Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: "#34d399" }
                            ColumnLayout {
                                spacing: 0
                                Layout.fillWidth: true
                                PC3.Label { text: hnote.model.summary || hnote.model.applicationName || ""; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                PC3.Label {
                                    visible: text.length > 0
                                    text: String(hnote.model.body || "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim()
                                    font.pixelSize: 11; opacity: 0.62; elide: Text.ElideRight; Layout.fillWidth: true
                                }
                            }
                            Kirigami.Icon {
                                source: root.widgetIconUrl("close")
                                isMask: true
                                color: Kirigami.Theme.textColor
                                opacity: hCloseArea.containsMouse ? 0.95 : 0.5
                                Layout.preferredWidth: 10
                                Layout.preferredHeight: 10
                                MouseArea {
                                    id: hCloseArea
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifications.close(notifications.index(hnote.index, 0))
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: musicW
                ColumnLayout {
                    id: musicCol
                    spacing: 8
                    /** True while a media player is on the bus. */
                    readonly property bool hasPlayer: root.player.length > 0
                    /** True while the player is playing. */
                    readonly property bool playing: String(root.unwrap(mpris.properties.PlaybackStatus, "")) === "Playing"
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 46
                            Layout.preferredHeight: 46
                            radius: 10
                            clip: true
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#8b5cf6" }
                                GradientStop { position: 1.0; color: "#22d3ee" }
                            }
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                visible: wArt.status !== Image.Ready
                                source: root.widgetIconUrl("music")
                                isMask: true
                                color: "#ffffff"
                                width: 18; height: 18
                            }
                            Image {
                                id: wArt
                                anchors.fill: parent
                                source: musicCol.hasPlayer ? root.meta("mpris:artUrl", "") : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                            }
                        }
                        WHero {
                            title: musicCol.hasPlayer ? root.meta("xesam:title", i18n("Unknown title")) : i18n("Nothing playing")
                            subtitle: musicCol.hasPlayer ? (root.meta("xesam:artist", "") || i18n("Unknown artist")) : i18n("Start any media player")
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: [
                                { icon: "media-skip-backward", cmd: "Previous", tip: i18n("Previous") },
                                { icon: "media-playback-start", cmd: "PlayPause", tip: i18n("Play or pause") },
                                { icon: "media-skip-forward", cmd: "Next", tip: i18n("Next") }
                            ]
                            delegate: WTile {
                                id: ctl
                                required property var modelData
                                implicitHeight: 38
                                clickable: root.player.length > 0
                                opacity: clickable ? 1 : 0.45
                                onClicked: root.playerCommand(modelData.cmd)
                                Item { Layout.fillWidth: true }
                                Kirigami.Icon {
                                    source: ctl.modelData.cmd === "PlayPause" && String(root.unwrap(mpris.properties.PlaybackStatus, "")) === "Playing"
                                            ? "media-playback-pause" : ctl.modelData.icon
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                }
                                Item { Layout.fillWidth: true }
                                PC3.ToolTip.text: ctl.modelData.tip
                            }
                        }
                    }
                }
            }
            Component {
                id: eventsW
                ColumnLayout {
                    spacing: 8
                    WHero {
                        title: !Agenda.available ? i18n("No calendar") : root.events.length === 0 ? i18n("Nothing today") : i18np("1 event today", "%1 events today", root.events.length)
                        subtitle: root.nextUp().length > 0 ? i18n("Next: %1", root.nextUp()) : Qt.formatDate(root.now, "dddd d MMMM")
                        action: i18n("Agenda")
                        actionIcon: root.widgetIconUrl("calendar")
                        onTriggered: root.openToday()
                    }
                    WTile {
                        visible: !Agenda.available
                        PC3.Label {
                            text: i18n("Export your calendar to ~/.local/share/zeroos/agenda.ics")
                            wrapMode: Text.Wrap; font.pixelSize: 12; opacity: 0.62; Layout.fillWidth: true
                        }
                    }
                    Repeater {
                        model: root.events.slice(0, 5)
                        delegate: WTile {
                            required property var modelData
                            PC3.Label {
                                text: modelData.allDay ? i18n("All day") : Qt.formatTime(modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))
                                font.family: "monospace"; font.pixelSize: 11; color: Kirigami.Theme.highlightColor
                                Layout.preferredWidth: Kirigami.Units.gridUnit * 3.6
                            }
                            PC3.Label { text: modelData.title; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }
                }
            }
            Component {
                id: shortcutsW
                ColumnLayout {
                    spacing: 8
                    /** Number of installed shortcut applications. */
                    readonly property int ready: homeLaunchers.count >= 0 ? root.shortcutApps.filter(a => root.rowIn(homeLaunchers, a.ids) >= 0).length : 0
                    id: shortcutsCol
                    WHero {
                        title: i18np("1 app ready", "%1 apps ready", shortcutsCol.ready)
                        subtitle: i18n("Each opens on its own Space")
                    }
                    GridLayout {
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8
                        Layout.fillWidth: true
                        Repeater {
                            model: root.shortcutApps
                            delegate: WTile {
                                id: sc
                                required property var modelData
                                readonly property bool installed: homeLaunchers.count >= 0 && root.rowIn(homeLaunchers, modelData.ids) >= 0
                                implicitHeight: 48
                                clickable: installed
                                opacity: installed ? 1 : 0.45
                                onClicked: root.openInSpace(modelData)
                                Kirigami.Icon { source: sc.modelData.icon; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    PC3.Label { text: sc.modelData.title; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    PC3.Label {
                                        text: sc.installed ? "0" + sc.modelData.space + " · " + (spaces.desktopNames[sc.modelData.space - 1] || "") : i18n("Not installed")
                                        font.family: sc.installed ? "monospace" : ""; font.pixelSize: 10; opacity: 0.55
                                        elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: notesW
                ColumnLayout {
                    spacing: 8
                    WHero {
                        title: Plasmoid.configuration.notes.length > 0 ? i18np("1 line", "%1 lines", String(Plasmoid.configuration.notes).split("\n").length) : i18n("Empty note")
                        subtitle: i18n("Saved on this computer as you type")
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 6
                        radius: 10
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                        border.width: 1
                        border.color: noteArea.activeFocus ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.09)
                        PC3.TextArea {
                            id: noteArea
                            anchors.fill: parent
                            anchors.margins: 2
                            wrapMode: TextEdit.Wrap
                            placeholderText: i18n("Important notes…")
                            text: Plasmoid.configuration.notes
                            background: null
                            onTextChanged: notesSave.restart()
                            Timer { id: notesSave; interval: 800; onTriggered: Plasmoid.configuration.notes = noteArea.text }
                        }
                    }
                }
            }
            Component {
                id: weatherW
                ColumnLayout {
                    spacing: 8
                    WHero { title: "—°"; subtitle: i18n("No weather source connected yet") }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: [i18n("Now"), i18n("Today"), i18n("Tomorrow")]
                            delegate: WTile {
                                required property string modelData
                                implicitHeight: 48
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    PC3.Label { text: modelData; font.pixelSize: 11; opacity: 0.6 }
                                    PC3.Label { text: "—"; font.family: "monospace"; font.pixelSize: 13; font.bold: true }
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: newsW
                ColumnLayout {
                    spacing: 8
                    WHero { title: i18n("Daily brief"); subtitle: i18n("No news source connected yet") }
                    Repeater {
                        model: 3
                        delegate: WTile {
                            Rectangle { Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3; color: Qt.alpha(Kirigami.Theme.textColor, 0.3) }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 4; color: Qt.alpha(Kirigami.Theme.textColor, 0.07) }
                        }
                    }
                }
            }
            Component {
                id: aiusageW
                ColumnLayout {
                    spacing: 8
                    WHero {
                        title: i18n("— tokens today")
                        subtitle: i18n("Not connected yet: comes from ZeroAI's status")
                        action: "ZeroAI"
                        actionIcon: root.widgetIconUrl("spark")
                        onTriggered: root.openZero()
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: [i18n("Local tokens"), i18n("Cloud tokens"), i18n("Cache hits")]
                            delegate: WTile {
                                required property string modelData
                                implicitHeight: 48
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    PC3.Label { text: modelData; font.pixelSize: 11; opacity: 0.6; elide: Text.ElideRight; Layout.fillWidth: true }
                                    PC3.Label { text: "—"; font.family: "monospace"; font.pixelSize: 13; font.bold: true }
                                }
                            }
                        }
                    }
                }
            }
            Component {
                id: billingW
                ColumnLayout {
                    spacing: 8
                    WHero { title: i18n("— of $25"); subtitle: i18n("This month · not connected yet") }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: [i18n("Spent"), i18n("Left"), i18n("Forecast")]
                            delegate: WTile {
                                required property string modelData
                                implicitHeight: 48
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    PC3.Label { text: modelData; font.pixelSize: 11; opacity: 0.6 }
                                    PC3.Label { text: "—"; font.family: "monospace"; font.pixelSize: 13; font.bold: true }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Cloud: the Connect card while KRDC is not on this Space (design section 17, OS-252).
        // No start or stop control: those stay in Zero's approved flow (OS-248).
        ColumnLayout {
            visible: root.mode === "cloud" && !root.krdcOnCloud
            width: Math.max(320, Math.min(420, desk.width))
            WindowCard {
                Layout.fillWidth: true
                title: i18n("Cloud desktop")
                iconName: "krdc"
                PC3.Label {
                    text: i18n("Instance: %1", String(root.unwrap(zeroStatus.properties.CloudInstance, i18n("unknown"))))
                }
                PC3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    text: i18n("RDP over the tailnet only. Clipboard and file sharing are off unless you turn them on for this session.")
                }
                PC3.Button {
                    /** Launcher row of KRDC, or -1 when it is not installed. */
                    readonly property int row: cloudWindows.count >= 0 ? root.krdcLauncherRow() : -1
                    text: row >= 0 ? i18n("Connect") : i18n("KRDC is not installed")
                    icon.name: "network-connect"
                    enabled: row >= 0
                    onClicked: cloudWindows.requestNewInstance(cloudWindows.makeModelIndex(row))
                }
            }
        }

        // Research: the resume strip and the Sources, Evidence and Synthesis columns (section 20).
        ResearchDesk {
            anchors.fill: parent
            visible: root.mode === "research"
        }

        // Personal: the sidebar of Personal applications and the widget board (section 19).
        PersonalDesk {
            anchors.fill: parent
            visible: root.mode === "personal"
            desk: root
            launchers: launchers
        }
    }
}

// ZeroOS Space desktops (docs/os/components/zeroos-spacedesk.md version 1; OS-205, OS-217 to OS-220,
// OS-232). One widget on the first display's desktop draws each Space's own content (Plasma's
// desktop belongs to a screen, not to a Space; V-SH90): on Home the ZeroOS and System Telemetry
// cards (OS-219), on Personal the icon column and the Agenda, Tasks and Notifications cards, and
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

    /** Index of the current Space, 0 to 4, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** What this Space shows: "home", "personal", "cloud" or "none". */
    readonly property string mode: spaceIndex === 0 ? "home" : spaceIndex === 4 ? "personal" : spaceIndex === 5 ? "cloud" : "none"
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
    /** The current time, refreshed every 10 s while Personal is shown. */
    property date now: new Date()
    /** Today's agenda occurrences (Personal). */
    property var events: []
    /** Last 60 s of CPU, RAM and temperature, one sample every 2 s, in memory only (Home). */
    property var history: ({ cpu: [], ram: [], temp: [] })
    /** The Personal icon column: title, icon and desktop file candidates; the first installed
     *  candidate is launched, an entry with none installed is hidden (design section 1). "today"
     *  opens the Today hub; History stays disabled until its own design (OS-220). */
    readonly property var personalApps: [
        { title: i18n("Element"), icon: "im-user", ids: ["im.riot.Riot.desktop", "element-desktop.desktop"] },
        { title: i18n("MemryNote"), icon: "view-calendar", ids: [] },
        { title: i18n("YT Music"), icon: "media-default-album", ids: [] },
        { title: i18n("Dolphin"), icon: "system-file-manager", ids: ["org.kde.dolphin.desktop"] },
        { title: i18n("Browser"), icon: "internet-web-browser", ids: ["org.mozilla.firefox.desktop", "firefox.desktop"] },
        { title: i18n("Tasks"), icon: "view-task", special: "today" },
        { title: i18n("History"), icon: "view-history", special: "disabled" }
    ]

    /** Invokes one of KWin's own shortcuts; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("spacedesk: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Opens Zero's overlay (Intent1.Ask with empty text, zeroai-session section 18). */
    function openZero() {
        DBus.SessionBus.asyncCall({ service: "org.zeroos.zeroai.Session1", path: "/org/zeroos/zeroai/Intent",
                                    iface: "org.zeroos.zeroai.Intent1", member: "Ask", arguments: [""] },
                                  function() {}, function() {});
    }

    /** Opens the Today hub through Plasma's "activate widget" shortcut, as Meta+W does. */
    function openToday() {
        const script = 'var p=panels().filter(function(p){return p.location=="top"&&p.screen==0})[0];'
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
        const m = i === 0 ? "home" : i === 4 ? "personal" : i === 5 ? "cloud" : "none";
        if (m === "personal") {
            root.events = Agenda.eventsOn(new Date());
        }
        // One line per Space change, read by dev/tests/spacedesk.sh (V-SH90).
        console.log("zeroos-spacedesk: space " + (i + 1) + " shows " + m);
    }
    Connections {
        target: Agenda
        function onChanged() { if (root.mode === "personal") root.events = Agenda.eventsOn(new Date()); }
    }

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
        service: root.mode === "cloud" ? "org.zeroos.zeroai.Session1" : ""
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

    /** One telemetry row: name, bar, a 60 s line and the value. */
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
        Layout.fillWidth: true
        PC3.Label { text: tr.label; opacity: 0.7; Layout.preferredWidth: Kirigami.Units.gridUnit * 3 }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            radius: 3
            color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
            Rectangle { width: parent.width * Math.max(0, Math.min(1, tr.fraction)); height: parent.height; radius: 3; color: Kirigami.Theme.highlightColor }
        }
        Canvas {
            id: line
            Layout.preferredWidth: Kirigami.Units.gridUnit * 4
            Layout.preferredHeight: Kirigami.Units.gridUnit
            Connections { target: root; function onHistoryChanged() { line.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d");
                const s = tr.samples || [];
                ctx.reset();
                if (s.length < 2) return;
                ctx.strokeStyle = Kirigami.Theme.highlightColor;
                ctx.lineWidth = 1.2;
                ctx.beginPath();
                s.forEach((v, i) => {
                    const x = (30 - s.length + i) * (width - 1) / 29;
                    const y = height - 1 - Math.max(0, Math.min(1, v / tr.maximum)) * (height - 2);
                    if (i) ctx.lineTo(x, y); else ctx.moveTo(x, y);
                });
                ctx.stroke();
            }
        }
        PC3.Label { text: tr.value; font.features: { "tnum": 1 }; Layout.preferredWidth: Kirigami.Units.gridUnit * 3; horizontalAlignment: Text.AlignRight }
    }

    /** A plain card of the Personal hub. */
    component HubCard: Rectangle {
        id: hc
        /** Title of the card. */
        property string title
        /** Body items. */
        default property alias content: hbody.data
        /** Items at the right of the title. */
        property alias actions: hactions.data
        Layout.fillWidth: true
        implicitHeight: hcol.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: 10
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.92)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
        ColumnLayout {
            id: hcol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing }
            RowLayout {
                Kirigami.Heading { level: 4; text: hc.title; Layout.fillWidth: true }
                RowLayout { id: hactions }
            }
            ColumnLayout { id: hbody; Layout.fillWidth: true; spacing: Kirigami.Units.smallSpacing }
        }
    }

    fullRepresentation: Item {
        id: desk
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: Kirigami.Units.gridUnit * 20

        // Home: two window-styled cards in a column 320 to 385 px wide (design section 1).
        ColumnLayout {
            visible: root.mode === "home"
            width: Math.max(320, Math.min(385, desk.width))
            spacing: Kirigami.Units.gridUnit

            WindowCard {
                Layout.fillWidth: true
                title: "ZeroOS"
                PC3.Label { text: i18n("ZeroOS Ready"); font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.3; font.bold: true }
                PC3.Button {
                    text: sessionWatcher.registered ? i18n("Ask ZeroAI") : i18n("ZeroAI off")
                    icon.name: "zeroai-logo"
                    enabled: sessionWatcher.registered
                    onClicked: root.openZero()
                }
                PC3.Label { text: i18n("Tasks"); opacity: 0.7 }
                Repeater {
                    model: Tasks.tasks.filter(t => !t.done).slice(0, 3)
                    delegate: PC3.Label { required property var modelData; text: "• " + modelData.text; elide: Text.ElideRight; Layout.fillWidth: true }
                }
                PC3.Label { visible: Tasks.tasks.filter(t => !t.done).length === 0; text: i18n("No open tasks"); opacity: 0.6 }
                GridLayout {
                    columns: 2
                    Layout.fillWidth: true
                    Repeater {
                        model: [1, 2, 3, 4]
                        delegate: PC3.Button {
                            required property int modelData
                            Layout.fillWidth: true
                            text: (modelData + 1) + " / " + (spaces.desktopNames[modelData] || "")
                            onClicked: root.kwinShortcut("Switch to Desktop " + (modelData + 1))
                        }
                    }
                }
            }

            WindowCard {
                Layout.fillWidth: true
                title: i18n("System Telemetry")
                iconName: "speedometer"
                TelemetryRow { label: i18n("CPU"); value: Math.round(cpu.value || 0) + " %"; fraction: (cpu.value || 0) / 100; samples: root.history.cpu }
                TelemetryRow { label: i18n("RAM"); value: Math.round(ram.value || 0) + " %"; fraction: (ram.value || 0) / 100; samples: root.history.ram }
                TelemetryRow {
                    /** The GPU helper's state. */
                    readonly property string gpuState: String(root.unwrap(gpu.properties.State, "unknown"))
                    label: i18n("GPU")
                    value: gpuState === "active" ? root.unwrap(gpu.properties.UtilizationPercent, 0) + " %"
                         : gpuState === "asleep" ? i18n("asleep") : "—"
                    fraction: gpuState === "active" ? root.unwrap(gpu.properties.UtilizationPercent, 0) / 100 : 0
                }
                TelemetryRow { label: i18n("Temp"); value: temp.value ? Math.round(temp.value) + " °C" : "—"; fraction: (temp.value || 0) / 100; samples: root.history.temp }
                PC3.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                    text: Health.available
                          ? i18n("Health %1 · root disk %2 %", String(Health.report.status !== undefined ? Health.report.status : i18n("unknown")),
                                 String(Health.report.root_used_pct !== undefined ? Health.report.root_used_pct : i18n("unknown")))
                          : i18n("Health report: unknown")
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

        // Personal: the icon column and the hub cards (design section 1).
        RowLayout {
            visible: root.mode === "personal"
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            spacing: Kirigami.Units.gridUnit

            ColumnLayout {
                Layout.preferredWidth: 72
                Layout.alignment: Qt.AlignTop
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: root.personalApps
                    delegate: PC3.ToolButton {
                        id: appButton
                        required property var modelData
                        /** Launcher row of the first installed candidate, or -1. */
                        readonly property int row: (modelData.ids && modelData.ids.length && launchers.count >= 0) ? root.launcherRow(modelData.ids) : -1
                        visible: modelData.special !== undefined || row >= 0
                        enabled: modelData.special !== "disabled"
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        contentItem: ColumnLayout {
                            spacing: 2
                            Kirigami.Icon { source: appButton.modelData.icon; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 36; Layout.preferredHeight: 36 }
                            PC3.Label { text: appButton.modelData.title; font: Kirigami.Theme.smallFont; Layout.alignment: Qt.AlignHCenter; elide: Text.ElideRight; Layout.maximumWidth: 56 }
                        }
                        PC3.ToolTip.text: modelData.special === "disabled" ? i18n("History: not available yet") : modelData.title
                        PC3.ToolTip.visible: hovered
                        onClicked: {
                            if (modelData.special === "today") {
                                root.openToday();
                            } else if (row >= 0) {
                                launchers.requestNewInstance(launchers.makeModelIndex(row));
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 22
                Layout.alignment: Qt.AlignTop
                spacing: Kirigami.Units.gridUnit

                HubCard {
                    title: i18n("Agenda")
                    RowLayout {   // week strip, today highlighted
                        Layout.fillWidth: true
                        Repeater {
                            model: 7
                            delegate: Rectangle {
                                id: dayCell
                                required property int index
                                /** The day this cell shows, Monday first. */
                                readonly property date day: new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() - ((root.now.getDay() + 6) % 7) + index)
                                /** True for today. */
                                readonly property bool today: day.toDateString() === root.now.toDateString()
                                Layout.fillWidth: true
                                Layout.preferredHeight: Kirigami.Units.gridUnit * 2
                                radius: 6
                                color: today ? Kirigami.Theme.highlightColor : "transparent"
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    PC3.Label { text: Qt.formatDate(dayCell.day, "ddd"); font: Kirigami.Theme.smallFont; Layout.alignment: Qt.AlignHCenter
                                                color: dayCell.today ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                                    PC3.Label { text: dayCell.day.getDate(); Layout.alignment: Qt.AlignHCenter
                                                color: dayCell.today ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                                }
                            }
                        }
                    }
                    PC3.Label { visible: root.nextUp().length > 0; text: i18n("Next: %1", root.nextUp()); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                    PC3.Label {
                        visible: !Agenda.available || root.events.length === 0
                        text: !Agenda.available ? i18n("No calendar") : i18n("Nothing today")
                        opacity: 0.6
                    }
                    Repeater {
                        model: root.events
                        delegate: PC3.Label {
                            required property var modelData
                            text: (modelData.allDay ? i18n("All day") : Qt.formatTime(modelData.start, Qt.locale().timeFormat(Locale.ShortFormat))) + "  " + modelData.title
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                HubCard {
                    title: i18n("Tasks")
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
                }

                HubCard {
                    title: i18n("Notifications")
                    actions: PC3.ToolButton {
                        text: i18n("Clear")
                        enabled: notifications.count > 0
                        onClicked: notifications.clear(NotificationManager.Notifications.ClearExpired)
                    }
                    PC3.Label { visible: notifications.count === 0; text: i18n("All clear"); opacity: 0.6 }
                    Repeater {
                        model: notifications
                        delegate: RowLayout {
                            id: note
                            required property var model
                            Layout.fillWidth: true
                            PC3.Label {
                                text: (note.model.summary || "") + (note.model.body ? " · " + String(note.model.body).replace(/<[^>]*>/g, "").trim() : "")
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            PC3.ToolButton {
                                text: i18n("+Task")
                                enabled: !Tasks.readOnly
                                onClicked: root.addTask(note.model.summary || "")
                            }
                        }
                    }
                }
            }
        }
    }
}

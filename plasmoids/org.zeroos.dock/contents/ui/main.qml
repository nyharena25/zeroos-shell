// ZeroOS dock (docs/os/components/zeroos-dock.md, version 1; OS-42, OS-202, OS-203, OS-204, OS-228).
// One 48 px row on the first display: the Today button, the current Space's pinned applications,
// the current Space's open windows from Plasma's task model, and the Ask ZeroAI input. The input
// never talks to Zero: Enter calls org.zeroos.zeroai.Intent1.Ask, which opens the overlay with the
// text filled in and sends nothing (AG-286). On Personal only a private input shows; it stays off
// until zeroai-session's Ask takes an incognito argument (OS-204). Applications start through
// Plasma's task model (KIO), never a shell; no file is written (OS-64).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    /** Pinned applications per Space index (design section 1). Each slot lists desktop file IDs
     *  in order of preference; the first one installed is used, a slot with none installed is
     *  left out. Artcraft (storytold/artcraft, Tauri identifier ai.artcraft.app) is pinned under its
     *  likely Flatpak and RPM desktop names until an installed copy confirms them (V-SH70). As in Plasma's
     *  task manager, a pinned application with a window on the Space shows in the windows group
     *  instead. */
    readonly property var pinTable: [
        [["org.kde.dolphin.desktop"], ["org.mozilla.firefox.desktop", "firefox.desktop"]],
        [["code.desktop", "com.visualstudio.code.desktop"], ["org.kde.konsole.desktop"],
         ["org.mozilla.firefox.desktop", "firefox.desktop"]],
        [["org.mozilla.firefox.desktop", "firefox.desktop"], ["org.kde.konsole.desktop"],
         ["org.onlyoffice.desktopeditors.desktop", "onlyoffice-desktopeditors.desktop"]],
        [["org.mozilla.firefox.desktop", "firefox.desktop"], ["ai.artcraft.app.desktop", "ArtCraft.desktop"]],
        [],
        []   // Cloud: nothing, not even the input (OS-250)
    ]
    /** Bus name that owns the overlay hand-over (zeroai-session section 18). */
    readonly property string sessionService: "org.zeroos.zeroai.Session1"
    /** Longest text the input accepts, in characters (design section 2). */
    readonly property int maxLength: 2000

    /** Position of the current Space, 0 to 4, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** True on the Personal Space (index 4). */
    readonly property bool personal: spaceIndex === 4
    /** True on the Cloud Space (index 5), where the dock shows nothing (OS-250). */
    readonly property bool cloud: spaceIndex === 5
    /** True while a process owns the session's bus name. */
    readonly property bool sessionPresent: sessionWatcher.registered
    /** Message shown under the input after a failed hand-over, empty otherwise. */
    property string handOverError: ""
    /** True while an Ask call waits for its reply. */
    property bool asking: false
    /** Rows of the task model that are pinned launchers to show, in table order. */
    property var pinnedRows: []
    /** Rows of the task model that are windows of the current Space. */
    property var windowRows: []

    /** Launcher URLs of a Space: every candidate of every slot, so the task model can tell which
     *  exist; refresh() then keeps the first existing candidate per slot. */
    function launchersFor(index) {
        const slots = index >= 0 && index < root.pinTable.length ? root.pinTable[index] : [];
        const out = [];
        slots.forEach(slot => slot.forEach(id => out.push("applications:" + id)));
        return out;
    }

    /** Re-reads the task model into pinnedRows and windowRows. The Space is read here, at call
     *  time, because inside a change handler a binding may still hold the previous Space. */
    function refresh() {
        const index = spaces.desktopIds.indexOf(spaces.currentDesktop);
        const byUrl = {};
        const wins = [];
        for (let i = 0; i < tasks.count; ++i) {
            const idx = tasks.makeModelIndex(i);
            if (tasks.data(idx, TaskManager.AbstractTasksModel.IsLauncher)) {
                const url = String(tasks.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon));
                const appId = String(tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "");
                // A missing desktop file still gets a name from its file name but no app id, so
                // only rows with an app id count as installed (V-SH74).
                if (appId.length > 0) {
                    byUrl[url.replace(/^applications:/, "")] = i;
                }
            } else if (tasks.data(idx, TaskManager.AbstractTasksModel.IsWindow)) {
                wins.push(i);
            }
        }
        const pins = [];
        const slots = index >= 0 && index < root.pinTable.length ? root.pinTable[index] : [];
        slots.forEach(slot => {
            const hit = slot.map(id => byUrl[id]).find(r => r !== undefined);
            if (hit !== undefined) {
                pins.push(hit);
            }
        });
        root.pinnedRows = pins;
        root.windowRows = wins;
        // One line per refresh, read by dev/tests/dock.sh (V-SH74).
        console.log("zeroos-dock: space " + (index + 1) + " pinned "
                    + pins.map(r => tasks.data(tasks.makeModelIndex(r), TaskManager.AbstractTasksModel.AppId)).join(",")
                    + " windows " + wins.length);
    }

    /** Opens or closes the Today hub of the first display's status bar: one fixed, read-only
     *  script asks Plasma for the hub's applet id, then Plasma's own "activate widget" shortcut
     *  toggles it, as Meta+W does (zeroos-dock.md section 2). */
    function toggleToday() {
        const script = 'var p=panels().filter(function(p){return p.location=="top"&&p.screen==0})[0];'
                     + 'var w=p?p.widgets("org.zeroos.today")[0]:null; print(w?w.id:"")';
        DBus.SessionBus.asyncCall({ service: "org.kde.plasmashell", path: "/PlasmaShell",
                                    iface: "org.kde.PlasmaShell", member: "evaluateScript",
                                    arguments: [script] }, function(reply) {
            const id = String(reply && reply.value !== undefined ? reply.value : reply).trim();
            if (id.length === 0) {
                console.warn("dock: no Today hub in the status bar");
                return;
            }
            DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/plasmashell",
                                        iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                        arguments: ["activate widget " + id] }, function() {}, function(r) {
                console.warn("dock: Today shortcut failed: " + (r.error ? r.error.message : r));
            });
        }, function(reply) {
            console.warn("dock: Today lookup failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Sends the input's text to the overlay through Ask; clears the input on success, keeps it
     *  and shows a message on error or after 2 s without a reply (design section 9). */
    function ask(text) {
        if (text.trim().length === 0 || !root.sessionPresent || root.personal || root.asking) {
            return;
        }
        root.asking = true;
        root.handOverError = "";
        askTimeout.restart();
        DBus.SessionBus.asyncCall({ service: root.sessionService, path: "/org/zeroos/zeroai/Intent",
                                    iface: "org.zeroos.zeroai.Intent1", member: "Ask",
                                    arguments: [text] }, function() {
            if (!askTimeout.running) {
                return;   // a reply after the timeout changes nothing
            }
            askTimeout.stop();
            root.asking = false;
            input.text = "";
        }, function(reply) {
            if (!askTimeout.running) {
                return;
            }
            askTimeout.stop();
            root.asking = false;
            root.handOverError = i18n("Could not open ZeroAI");
            console.warn("dock: Ask failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    TaskManager.VirtualDesktopInfo {
        id: spaces
        onCurrentDesktopChanged: refreshLater.restart()
    }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        filterByVirtualDesktop: true
        filterByActivity: true
        virtualDesktop: spaces.currentDesktop
        activity: activities.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launchInPlace: false
        launcherList: root.launchersFor(root.spaceIndex)
        onCountChanged: refreshLater.restart()
        onDataChanged: refreshLater.restart()
        onLauncherListChanged: refreshLater.restart()
    }

    // Coalesces bursts of model changes into one refresh.
    Timer { id: refreshLater; interval: 50; onTriggered: root.refresh() }
    Component.onCompleted: refreshLater.restart()

    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: root.sessionService
    }

    // The hand-over times out after 2 s (design section 9).
    Timer {
        id: askTimeout
        interval: 2000
        onTriggered: {
            root.asking = false;
            root.handOverError = i18n("Could not open ZeroAI");
        }
    }

    /** One icon of the dock: a pinned application or an open window. */
    component TaskButton: PC3.ToolButton {
        id: button
        /** Row of the task model this button stands for. */
        property int row: -1
        /** True for an open window, false for a pinned launcher. */
        property bool isWindow: false
        /** The model index of row. */
        readonly property var modelIndex: tasks.makeModelIndex(row)
        /** True for the active window. */
        readonly property bool active: isWindow && tasks.data(modelIndex, TaskManager.AbstractTasksModel.IsActive) === true
        Layout.preferredWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
        Layout.preferredHeight: Layout.preferredWidth
        // The task model gives a QIcon, which only Kirigami.Icon accepts (not icon.source).
        contentItem: Kirigami.Icon {
            source: tasks.data(button.modelIndex, Qt.DecorationRole) || "applications-other"
            implicitWidth: Kirigami.Units.iconSizes.medium
            implicitHeight: Kirigami.Units.iconSizes.medium
        }
        PC3.ToolTip.text: String(tasks.data(modelIndex, Qt.DisplayRole) || tasks.data(modelIndex, TaskManager.AbstractTasksModel.AppName) || "")
        PC3.ToolTip.visible: hovered
        onClicked: {
            if (!isWindow) {
                tasks.requestNewInstance(modelIndex);
            } else if (active) {
                tasks.requestToggleMinimized(modelIndex);
            } else {
                tasks.requestActivate(modelIndex);
            }
        }
        Rectangle {   // running mark under open windows; wider for the active one
            visible: button.isWindow
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            width: button.active ? Kirigami.Units.gridUnit : Kirigami.Units.smallSpacing
            height: 2
            radius: 1
            color: button.active ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.5)
        }
    }

    /** A thin vertical separator between groups. */
    component Separator: Rectangle {
        Layout.preferredWidth: 1
        Layout.preferredHeight: 18
        Layout.alignment: Qt.AlignVCenter
        color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
    }

    preferredRepresentation: fullRepresentation
    fullRepresentation: RowLayout {
        visible: !root.cloud
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        spacing: Kirigami.Units.smallSpacing

        PC3.ToolButton {
            visible: !root.personal
            icon.name: "view-calendar-day"
            text: i18n("Today")
            display: PC3.AbstractButton.TextBesideIcon
            Layout.minimumWidth: implicitWidth
            PC3.ToolTip.text: i18n("Today (Meta+W)")
            PC3.ToolTip.visible: hovered
            onClicked: root.toggleToday()
        }
        Separator { visible: !root.personal && root.pinnedRows.length > 0 }
        Repeater {
            model: root.personal ? [] : root.pinnedRows
            delegate: TaskButton { required property int modelData; row: modelData; isWindow: false }
        }
        Separator { visible: !root.personal && root.windowRows.length > 0 }
        Repeater {
            model: root.personal ? [] : root.windowRows
            delegate: TaskButton { required property int modelData; row: modelData; isWindow: true }
        }
        Separator { visible: !root.personal }

        ColumnLayout {
            spacing: 0
            PC3.TextField {
                id: input
                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                maximumLength: root.maxLength
                enabled: root.sessionPresent && !root.personal && !root.asking
                placeholderText: root.personal ? i18n("Ask ZeroAI privately… (not available yet)")
                               : root.sessionPresent ? i18n("Ask ZeroAI…") : i18n("ZeroAI off")
                onAccepted: root.ask(text)
                onTextChanged: root.handOverError = ""
                Keys.onEscapePressed: { text = ""; root.handOverError = ""; }
            }
            PC3.Label {
                visible: root.handOverError.length > 0
                text: root.handOverError
                color: Kirigami.Theme.negativeTextColor
                font: Kirigami.Theme.smallFont
            }
        }
    }
}

// ZeroOS dock (docs/os/components/zeroos-dock.md, version 1; OS-42, OS-202, OS-203, OS-204, OS-228).
// One 48 px row centered on the first display: the current Space's pinned applications,
// the current Space's open windows from Plasma's task model, and the Ask ZeroAI input. The input
// never talks to Zero: Enter or Ask calls org.zeroos.zeroai.Intent1.Ask, which opens the overlay with the
// text filled in and sends nothing (AG-286). On Personal only a private input shows; it stays off
// until zeroai-session's Ask takes an incognito argument (OS-204). Applications start through
// Plasma's task model (KIO), never a shell; no file is written (OS-64).
// On Home the input also searches every installed application through KRunner's applications
// runner (krunner_services, through Milou's results model): the results show in the popup above
// Zero's output, a click or Enter opens one, and Ask still hands the text to Zero (OS-259).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.milou as Milou

PlasmoidItem {
    id: root

    /** Pinned applications per Space index (design section 1). Each slot lists desktop file IDs
     *  in order of preference; the first one installed is used. Every slot shows even when nothing
     *  is installed for it; such a slot is dimmed and says so (OS-254). `home` returns to Space 1. */
    readonly property var browser: ({ label: "Browser", icon: "internet-web-browser", dockIcon: "browser",
        ids: ["org.mozilla.firefox.desktop", "firefox.desktop", "org.chromium.Chromium.desktop",
              "chromium-browser.desktop", "com.brave.Browser.desktop", "brave-browser.desktop",
              "app.zen_browser.zen.desktop", "org.kde.falkon.desktop"] })
    readonly property var konsole: ({ label: "Terminal (Konsole)", icon: "utilities-terminal", dockIcon: "terminal",
        ids: ["org.kde.konsole.desktop"] })
    /** Slots in the owner's design (ZEROOS-DESKTOP-DESIGN.md section 6). */
    readonly property var pinTable: [
        [{ label: "Home", icon: "go-home", dockIcon: "home", home: true },
         { label: "Dolphin (Files)", icon: "system-file-manager", dockIcon: "files", ids: ["org.kde.dolphin.desktop"] },
         browser],
        [{ label: "VS Code", icon: "com.visualstudio.code", dockIcon: "code",
           ids: ["code.desktop", "com.visualstudio.code.desktop"] },
         konsole, browser],
        [browser, konsole,
         { label: "ONLYOFFICE", icon: "onlyoffice-desktopeditors", dockIcon: "office",
           ids: ["org.onlyoffice.desktopeditors.desktop", "onlyoffice-desktopeditors.desktop"] }],
        [browser,
         { label: "Artcraft", icon: "applications-graphics", dockIcon: "creative",
           ids: ["ai.artcraft.app.desktop", "ArtCraft.desktop"] }],
        [],
        []   // Cloud: nothing, not even the input (OS-250)
    ]
    /** Bus name that owns the overlay hand-over (zeroai-session section 18). */
    readonly property string sessionService: "org.zeroos.zeroai.Session1"
    /** Planned session bus name for the full ZeroAI workspace (AG-291). */
    readonly property string appService: "org.zeroos.zeroai.App1"
    /** Longest text the input accepts, in characters (design section 2). */
    readonly property int maxLength: 2000

    /** Position of the current Space, 0 to 5, or -1. */
    readonly property int spaceIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** True on the Personal Space (index 4). */
    readonly property bool personal: spaceIndex === 4
    /** True on the Cloud Space (index 5), where the dock hides (OS-250). */
    readonly property bool cloud: spaceIndex === 5
    /** True on Home, where the input searches the installed applications. */
    readonly property bool home: spaceIndex === 0
    /** True while Home's input has text, so the popup lists matching applications. */
    readonly property bool searching: home && queryText.trim().length > 0
    /** True while a process owns the session's bus name. */
    readonly property bool sessionPresent: sessionWatcher.registered
    /** True while zeroai-app owns its D-Bus name. */
    readonly property bool appPresent: appWatcher.registered
    /** Shared text synced between the dock field and popup field. */
    property string queryText: ""
    /** Output cards shown below the input in the dock popup: { prompt, response, state, timestamp }. */
    property var outputEntries: []
    /** True while pointer hovers the Ask pill, requesting input activation on the dock panel. */
    property bool askHovered: false
    /** True while either input field holds active keyboard focus. */
    property bool inputFocused: false
    /** Prompt awaiting an Intent1.Ask reply. */
    property string pendingPrompt: ""
    /** Message shown as a tooltip on the input after a failed hand-over, empty otherwise. */
    property string handOverError: ""
    /** True while an Ask call waits for its reply. */
    property bool asking: false
    /** The panel hiding mode last sent for the dock panel, so identical scripts are skipped. */
    property string sentHiding: ""
    /** Pinned slots to show, in table order: { row, label, icon, dockIcon, home }. */
    property var pinnedRows: []
    /** Rows of the task model that are windows of the current Space. */
    property var windowRows: []

    /** Asks the popup input field to grab active focus after expansion. */
    signal focusPopupInput()

    Plasmoid.status: (!root.cloud && (root.askHovered || root.inputFocused || root.expanded))
        ? PlasmaCore.Types.AcceptingInputStatus
        : PlasmaCore.Types.PassiveStatus

    /** Package URL of a crisp monochrome dock outline icon. */
    function dockIconUrl(name) {
        return Qt.resolvedUrl("../icons/dock-" + name + ".svg");
    }

    /** Returns the monochrome dock icon key for a known desktop appId, or "" for Plasma's QIcon. */
    function iconForAppId(appId) {
        const id = String(appId || "").toLowerCase();
        if (id.indexOf("dolphin") >= 0) return "files";
        if (id.indexOf("firefox") >= 0 || id.indexOf("chromium") >= 0 || id.indexOf("brave") >= 0
            || id.indexOf("zen") >= 0 || id.indexOf("falkon") >= 0) return "browser";
        if (id.indexOf("code") >= 0) return "code";
        if (id.indexOf("konsole") >= 0) return "terminal";
        if (id.indexOf("onlyoffice") >= 0) return "office";
        if (id.indexOf("artcraft") >= 0) return "creative";
        return "";
    }

    /** Launcher URLs of a Space: every candidate of every slot, so the task model can tell which
     *  exist; refresh() then keeps the first existing candidate per slot. */
    function launchersFor(index) {
        const slots = index >= 0 && index < root.pinTable.length ? root.pinTable[index] : [];
        const out = [];
        slots.forEach(slot => (slot.ids || []).forEach(id => out.push("applications:" + id)));
        return out;
    }

    /** Hides the dock panel on Cloud (Space 6) and restores dodgewindows elsewhere. */
    function applyPanelHiding() {
        const idx = spaces.desktopIds.indexOf(spaces.currentDesktop);
        const mode = idx === 5 ? "autohide" : "dodgewindows";
        if (mode === root.sentHiding) {
            return;
        }
        root.sentHiding = mode;
        const script = mode === "autohide"
            ? 'panels().forEach(function(p){if(p.widgets("org.zeroos.dock").length){p.hiding="autohide"}})'
            : 'panels().forEach(function(p){if(p.widgets("org.zeroos.dock").length){p.hiding="dodgewindows"}})';
        DBus.SessionBus.asyncCall({ service: "org.kde.plasmashell", path: "/PlasmaShell",
                                    iface: "org.kde.PlasmaShell", member: "evaluateScript",
                                    arguments: [script] }, function() {}, function() {});
    }

    /** Re-reads the task model into pinnedRows and windowRows. The Space is read here, at call
     *  time, because inside a change handler a binding may still hold the previous Space. */
    function refresh() {
        const index = spaces.desktopIds.indexOf(spaces.currentDesktop);
        const byUrl = {};
        const wins = [];
        const running = {};   // app ids with a window here: their launcher row is hidden by the model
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
                running[String(tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "")] = true;
            }
        }
        const pins = [];
        const slots = index >= 0 && index < root.pinTable.length ? root.pinTable[index] : [];
        slots.forEach(slot => {
            const hit = (slot.ids || []).map(id => byUrl[id]).find(r => r !== undefined);
            if (hit === undefined && (slot.ids || []).some(id => running[id.replace(/\.desktop$/, "")])) {
                return;   // running: its window shows in the windows group instead
            }
            pins.push({ row: hit === undefined ? -1 : hit, label: slot.label, icon: slot.icon,
                        dockIcon: slot.dockIcon || "", home: slot.home === true });
        });
        root.pinnedRows = pins;
        root.windowRows = wins;
        root.applyPanelHiding();
        // One line per refresh, read by dev/tests/dock.sh (V-SH74).
        console.log("zeroos-dock: space " + (index + 1) + " pinned "
                    + pins.map(p => p.home ? "home" : p.row < 0 ? "missing:" + p.label.split(" ")[0]
                               : tasks.data(tasks.makeModelIndex(p.row), TaskManager.AbstractTasksModel.AppId)).join(",")
                    + " windows " + wins.length);
    }

    /** Appends a prompt + text response card to the output section below the input. */
    function appendOutput(prompt, response, state) {
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        const next = root.outputEntries.slice();
        next.push({
            prompt: prompt,
            response: response,
            state: state,
            timestamp: hh + ":" + mm
        });
        if (next.length > 20) {
            next.shift();
        }
        root.outputEntries = next;
    }

    /** Clears all cards from the output section. */
    function clearOutput() {
        root.outputEntries = [];
    }

    /** Opens or focuses the full ZeroAI Chat application via D-Bus or Plasma's task model. */
    function openZeroAiApp() {
        if (root.appPresent) {
            DBus.SessionBus.asyncCall({
                service: root.appService,
                path: "/org/zeroos/zeroai/App1",
                iface: "org.zeroos.zeroai.App1",
                member: "ShowMode",
                arguments: ["chat"]
            }, function() {}, function() {});
            return;
        }
        for (let i = 0; i < zeroaiAppTasks.count; ++i) {
            const idx = zeroaiAppTasks.makeModelIndex(i);
            if (!zeroaiAppTasks.data(idx, TaskManager.AbstractTasksModel.IsWindow)) {
                continue;
            }
            const appId = String(zeroaiAppTasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            const url = String(zeroaiAppTasks.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon) || "").toLowerCase();
            if (appId.indexOf("zeroai") >= 0 || url.indexOf("zeroai") >= 0) {
                zeroaiAppTasks.requestActivate(idx);
                return;
            }
        }
        for (let i = 0; i < zeroaiAppTasks.count; ++i) {
            const idx = zeroaiAppTasks.makeModelIndex(i);
            if (zeroaiAppTasks.data(idx, TaskManager.AbstractTasksModel.IsLauncher)
                && String(zeroaiAppTasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "").length > 0) {
                zeroaiAppTasks.requestNewInstance(idx);
                return;
            }
        }
        root.handOverError = i18n("ZeroAI app is not installed yet");
    }

    /** Submits input text through Intent1.Ask when core session is present, or records honest
     *  standalone feedback in the output section below the input. */
    function ask(text, allowEmpty) {
        const trimmed = String(text || "").trim();
        if (trimmed.length === 0) {
            if (allowEmpty) {
                root.expanded = !root.expanded;
            }
            return;
        }
        if (root.asking) {
            return;
        }
        root.handOverError = "";
        root.queryText = "";
        root.expanded = true;

        if (root.personal) {
            root.appendOutput(
                trimmed,
                i18n("Private asks arrive with ZeroAI's incognito mode."),
                "private"
            );
            return;
        }
        if (!root.sessionPresent) {
            root.appendOutput(
                trimmed,
                i18n("ZeroAI core is not connected yet. Your prompt was received locally — open ZeroAI Chat or start zeroai-core for live replies."),
                "standalone"
            );
            return;
        }
        root.asking = true;
        root.pendingPrompt = trimmed;
        askTimeout.restart();
        DBus.SessionBus.asyncCall({ service: root.sessionService, path: "/org/zeroos/zeroai/Intent",
                                    iface: "org.zeroos.zeroai.Intent1", member: "Ask",
                                    arguments: [trimmed] }, function(reply) {
            if (!askTimeout.running) {
                return;   // a reply after the timeout changes nothing
            }
            askTimeout.stop();
            root.asking = false;
            const sentPrompt = root.pendingPrompt;
            root.pendingPrompt = "";
            const replyText = (typeof reply === "string" && reply.trim().length > 0)
                ? reply.trim()
                : (reply && typeof reply.value === "string" && reply.value.trim().length > 0)
                    ? reply.value.trim()
                    : i18n("Sent to ZeroAI.");
            root.appendOutput(sentPrompt, replyText, "sent");
        }, function(reply) {
            if (!askTimeout.running) {
                return;
            }
            askTimeout.stop();
            root.asking = false;
            const sentPrompt = root.pendingPrompt;
            root.pendingPrompt = "";
            root.handOverError = i18n("Could not reach ZeroAI");
            root.appendOutput(sentPrompt, i18n("Could not reach ZeroAI core."), "error");
            console.warn("dock: Ask failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Opens the application at a row of the search results; returns true when one started. */
    function openApp(row) {
        if (row < 0 || row >= root.appCount) {
            return false;
        }
        const ok = appResults.run(appResults.index(row, 0));
        if (ok) {
            console.log("zeroos-dock: opened app " + appResults.data(appResults.index(row, 0), Qt.DisplayRole));
            root.queryText = "";
            root.expanded = false;
        }
        return ok;
    }

    /** Enter in the input: on Home with a match, open the first application; otherwise ask Zero. */
    function enter() {
        if (root.searching && root.appCount > 0) {
            root.openApp(0);
            return;
        }
        root.ask(root.queryText, false);
    }

    /** Every installed application matching the input on Home (KRunner's applications runner). */
    Milou.ResultsModel {
        id: appResults
        singleRunner: "krunner_services"
        queryString: root.searching ? root.queryText.trim() : ""
        limit: 8
    }
    /** Rows in appResults (a proxy model, which has no count property of its own). */
    property int appCount: 0
    Connections {
        target: appResults
        function onRowsInserted() { root.appCount = appResults.rowCount(); }
        function onRowsRemoved() { root.appCount = appResults.rowCount(); }
        function onModelReset() { root.appCount = appResults.rowCount(); }
        function onLayoutChanged() { root.appCount = appResults.rowCount(); }
    }

    /** Submits the active input text, or toggles the input+output popup when empty. */
    function submitOrOpen() {
        root.ask(root.queryText, true);
    }

    onExpandedChanged: {
        if (root.expanded) {
            focusPopupTimer.restart();
        }
    }

    Timer {
        id: focusPopupTimer
        interval: 40
        onTriggered: root.focusPopupInput()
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
    TaskManager.TasksModel {
        id: zeroaiAppTasks
        filterByVirtualDesktop: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
        separateLaunchers: true
        launchInPlace: false
        launcherList: ["applications:org.zeroos.zeroai.app.desktop"]
    }

    // Coalesces bursts of model changes into one refresh.
    Timer { id: refreshLater; interval: 50; onTriggered: root.refresh() }
    Component.onCompleted: refreshLater.restart()

    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: root.sessionService
    }
    DBus.DBusServiceWatcher {
        id: appWatcher
        busType: DBus.BusType.Session
        watchedService: root.appService
    }

    // The hand-over times out after 2 s (design section 9).
    Timer {
        id: askTimeout
        interval: 2000
        onTriggered: {
            root.asking = false;
            const sentPrompt = root.pendingPrompt;
            root.pendingPrompt = "";
            root.handOverError = i18n("Timed out waiting for ZeroAI");
            if (sentPrompt.length > 0) {
                root.appendOutput(sentPrompt, i18n("Timed out waiting for ZeroAI core."), "error");
            }
        }
    }

    /** Switches to Space 1 through KWin's own shortcut, as Meta+1 does. */
    function goHome() {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: ["Switch to Desktop 1"] }, function() {}, function(r) {
            console.warn("dock: Home failed: " + (r.error ? r.error.message : r));
        });
    }

    /** A pinned slot whose row is -1: the Home button, or an application that is not installed. */
    component SlotButton: PC3.ToolButton {
        id: slotButton
        /** The slot: { label, icon, dockIcon, home }. */
        property var slot: ({})
        /** True when this slot is the active Home indicator on Space 1. */
        readonly property bool isHomeActive: slot.home === true && root.spaceIndex === 0
        enabled: slot.home === true
        opacity: enabled ? 1 : 0.42
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        padding: 0
        background: Rectangle {
            radius: 8
            color: slotButton.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        contentItem: Kirigami.Icon {
            source: slotButton.slot.dockIcon
                ? root.dockIconUrl(slotButton.slot.dockIcon)
                : (slotButton.slot.icon || "applications-other")
            fallback: slotButton.slot.icon || "applications-other"
            isMask: Boolean(slotButton.slot.dockIcon)
            color: slotButton.isHomeActive
                ? Kirigami.Theme.textColor
                : Qt.alpha(Kirigami.Theme.textColor, 0.82)
            implicitWidth: 18
            implicitHeight: 18
        }
        PC3.ToolTip.text: slot.home ? i18n("Home") : i18n("%1 is not installed", slot.label || "")
        PC3.ToolTip.visible: hovered
        onClicked: root.goHome()
        Rectangle {   // active indicator bar under Home while on Space 1
            visible: slotButton.isHomeActive
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
            width: 12; height: 2.5; radius: 1.5
            color: Kirigami.Theme.highlightColor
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
        /** Monochrome outline icon key for known apps, or empty for Plasma's QIcon. */
        readonly property string monoIcon: root.iconForAppId(tasks.data(modelIndex, TaskManager.AbstractTasksModel.AppId))
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        padding: 0
        background: Rectangle {
            radius: 8
            color: button.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        // Known ZeroOS apps use crisp monochrome outline SVGs; other windows use Plasma's QIcon.
        contentItem: Kirigami.Icon {
            source: button.monoIcon.length > 0
                ? root.dockIconUrl(button.monoIcon)
                : (tasks.data(button.modelIndex, Qt.DecorationRole) || "applications-other")
            isMask: button.monoIcon.length > 0
            color: button.active ? Kirigami.Theme.textColor : Qt.alpha(Kirigami.Theme.textColor, 0.85)
            implicitWidth: 18
            implicitHeight: 18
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
        Rectangle {   // running mark under open windows; wider and highlighted for the active one
            visible: button.isWindow
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
            width: button.active ? 12 : 5
            height: 2.5
            radius: 1.5
            color: button.active ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.55)
        }
    }

    /** A thin vertical separator between pinned and running groups. */
    component Separator: Rectangle {
        Layout.preferredWidth: 1
        Layout.preferredHeight: 18
        Layout.alignment: Qt.AlignVCenter
        color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
    }

    preferredRepresentation: compactRepresentation

    compactRepresentation: RowLayout {
        id: compactRow
        visible: !root.cloud
        Layout.minimumWidth: root.cloud ? 0 : implicitWidth
        Layout.preferredWidth: root.cloud ? 0 : implicitWidth
        spacing: 8

        // Left floating pill: pinned Space icons + running windows (hidden on Personal).
        Rectangle {
            visible: !root.personal
            Layout.preferredWidth: appsRow.implicitWidth + 12
            Layout.preferredHeight: 38
            radius: 10
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.56)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            RowLayout {
                id: appsRow
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: root.personal ? [] : root.pinnedRows
                    delegate: Loader {
                        id: pin
                        required property var modelData
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        sourceComponent: pin.modelData.row < 0 ? slotComponent : taskComponent
                        Component { id: slotComponent; SlotButton { slot: pin.modelData } }
                        Component { id: taskComponent; TaskButton { row: pin.modelData.row; isWindow: false } }
                    }
                }
                Separator { visible: !root.personal && root.windowRows.length > 0 }
                Repeater {
                    model: root.personal ? [] : root.windowRows
                    delegate: TaskButton { required property int modelData; row: modelData; isWindow: true }
                }
            }
        }

        // Right floating pill: universal Ask ZeroAI input + violet Ask button.
        Rectangle {
            id: askPill
            Layout.preferredWidth: root.personal ? 420 : 320
            Layout.preferredHeight: 38
            radius: 10
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.58)
            border.width: 1
            border.color: (dockInput.activeFocus || askHover.hovered || root.expanded)
                ? Kirigami.Theme.highlightColor
                : Qt.alpha(Kirigami.Theme.textColor, 0.16)
            Behavior on border.color { ColorAnimation { duration: 150 } }

            HoverHandler {
                id: askHover
                onHoveredChanged: root.askHovered = hovered
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 11; rightMargin: 5 }
                spacing: 8

                Kirigami.Icon {
                    source: "zeroai-logo"
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 15
                    Layout.alignment: Qt.AlignVCenter
                }

                PC3.TextField {
                    id: dockInput
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    maximumLength: root.maxLength
                    enabled: !root.asking
                    placeholderText: root.personal ? i18n("Ask ZeroAI privately…") : root.home ? i18n("Search apps or ask ZeroAI…") : i18n("Ask ZeroAI…")
                    background: Item {}
                    leftPadding: 0
                    rightPadding: 0
                    topPadding: 0
                    bottomPadding: 0
                    font.pixelSize: 12
                    Component.onCompleted: text = root.queryText
                    onTextEdited: {
                        root.queryText = text;
                        if (root.searching && !root.expanded) root.expanded = true;
                    }
                    onActiveFocusChanged: root.inputFocused = activeFocus
                    onAccepted: root.enter()
                    Keys.onEscapePressed: {
                        root.queryText = "";
                        root.handOverError = "";
                        root.expanded = false;
                    }
                    TapHandler {
                        onTapped: {
                            root.inputFocused = true;
                            dockInput.forceActiveFocus();
                        }
                    }
                    Connections {
                        target: root
                        function onQueryTextChanged() {
                            if (dockInput.text !== root.queryText) {
                                dockInput.text = root.queryText;
                            }
                        }
                    }
                }

                PC3.ToolButton {
                    visible: root.outputEntries.length > 0 || root.expanded
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignVCenter
                    padding: 0
                    icon.name: root.expanded ? "go-down-symbolic" : "go-up-symbolic"
                    PC3.ToolTip.text: root.expanded ? i18n("Hide output panel") : i18n("Show output panel")
                    PC3.ToolTip.visible: hovered
                    onClicked: root.expanded = !root.expanded
                }

                Rectangle {
                    id: askBtn
                    Layout.preferredWidth: askLabel.implicitWidth + 22
                    Layout.preferredHeight: 28
                    Layout.alignment: Qt.AlignVCenter
                    radius: 7
                    opacity: root.asking ? 0.65 : (askBtnArea.containsMouse ? 1.0 : 0.94)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#8b5cf6" }
                        GradientStop { position: 1.0; color: "#7c3aed" }
                    }
                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    PC3.Label {
                        id: askLabel
                        anchors.centerIn: parent
                        text: i18n("Ask")
                        color: "#ffffff"
                        font.bold: true
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: askBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.asking
                        onClicked: root.submitOrOpen()
                    }
                }
            }

            PC3.ToolTip.visible: root.handOverError.length > 0
            PC3.ToolTip.text: root.handOverError
        }
    }

    fullRepresentation: ColumnLayout {
        id: askPopup
        Layout.preferredWidth: 520
        Layout.minimumWidth: 420
        Layout.preferredHeight: root.searching ? 480 : 320
        Layout.minimumHeight: 220
        spacing: 10

        // Top section: text input bar.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: 10
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.72)
            border.width: 1
            border.color: popupInput.activeFocus
                ? Kirigami.Theme.highlightColor
                : Qt.alpha(Kirigami.Theme.textColor, 0.16)

            RowLayout {
                anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
                spacing: 8

                Kirigami.Icon {
                    source: "zeroai-logo"
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 15
                    Layout.alignment: Qt.AlignVCenter
                }

                PC3.TextField {
                    id: popupInput
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    maximumLength: root.maxLength
                    enabled: !root.asking
                    placeholderText: root.personal ? i18n("Ask ZeroAI privately…") : root.home ? i18n("Search apps or ask ZeroAI…") : i18n("Ask ZeroAI…")
                    background: Item {}
                    leftPadding: 0
                    rightPadding: 0
                    topPadding: 0
                    bottomPadding: 0
                    font.pixelSize: 12
                    Component.onCompleted: {
                        text = root.queryText;
                        if (root.expanded) {
                            forceActiveFocus();
                            cursorPosition = text.length;
                        }
                    }
                    onTextEdited: root.queryText = text
                    onActiveFocusChanged: root.inputFocused = activeFocus
                    onAccepted: root.enter()
                    Keys.onEscapePressed: root.expanded = false
                    Connections {
                        target: root
                        function onQueryTextChanged() {
                            if (popupInput.text !== root.queryText) {
                                popupInput.text = root.queryText;
                            }
                        }
                        function onFocusPopupInput() {
                            popupInput.forceActiveFocus();
                            popupInput.cursorPosition = popupInput.text.length;
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: popupAskLabel.implicitWidth + 22
                    Layout.preferredHeight: 30
                    Layout.alignment: Qt.AlignVCenter
                    radius: 7
                    opacity: root.asking ? 0.65 : (popupAskArea.containsMouse ? 1.0 : 0.94)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#8b5cf6" }
                        GradientStop { position: 1.0; color: "#7c3aed" }
                    }

                    PC3.Label {
                        id: popupAskLabel
                        anchors.centerIn: parent
                        text: root.asking ? i18n("Sending…") : i18n("Ask")
                        color: "#ffffff"
                        font.bold: true
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: popupAskArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.asking
                        onClicked: root.ask(root.queryText, false)
                    }
                }
            }
        }

        // Home: the installed applications matching the input, above Zero's output.
        Rectangle {
            visible: root.searching
            Layout.fillWidth: true
            Layout.preferredHeight: appsCol.implicitHeight + 20
            radius: 10
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.56)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            ColumnLayout {
                id: appsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    PC3.Label { text: i18n("APPS"); font.pixelSize: 10; font.bold: true; opacity: 0.6 }
                    PC3.Label {
                        text: appResults.querying ? i18n("Searching…") : i18np("1 match", "%1 matches", root.appCount)
                        font.pixelSize: 10; opacity: 0.5; Layout.fillWidth: true
                    }
                    PC3.Label { visible: root.appCount > 0; text: i18n("Enter opens the first"); font.pixelSize: 10; opacity: 0.5 }
                }
                PC3.Label {
                    visible: !appResults.querying && root.appCount === 0
                    text: i18n("No installed application matches. Ask sends the text to ZeroAI.")
                    font.pixelSize: 12; opacity: 0.62; wrapMode: Text.Wrap; Layout.fillWidth: true
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6
                    Repeater {
                        model: appResults
                        delegate: Rectangle {
                            id: appTile
                            required property int index
                            required property var model
                            Layout.fillWidth: true
                            implicitHeight: 44
                            radius: 10
                            color: appArea.containsMouse || index === 0 ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : Qt.alpha(Kirigami.Theme.textColor, 0.04)
                            border.width: 1
                            border.color: appArea.containsMouse ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.09)
                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 10
                                Kirigami.Icon { source: appTile.model.decoration; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                                ColumnLayout {
                                    spacing: 0
                                    Layout.fillWidth: true
                                    PC3.Label { text: appTile.model.display || ""; font.pixelSize: 12; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                                    PC3.Label { visible: text.length > 0; text: appTile.model.subtext || ""; font.pixelSize: 10; opacity: 0.55; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                            }
                            MouseArea {
                                id: appArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openApp(appTile.index)
                            }
                        }
                    }
                }
            }
        }

        // Section directly below the input: text output area.
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.56)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    PC3.Label {
                        text: i18n("OUTPUT")
                        font.pixelSize: 10
                        font.bold: true
                        opacity: 0.6
                    }

                    Rectangle {
                        radius: 6
                        implicitHeight: 20
                        implicitWidth: statusText.implicitWidth + 12
                        color: root.personal
                            ? Qt.alpha("#a78bfa", 0.16)
                            : (root.sessionPresent ? Qt.alpha("#34d399", 0.16) : Qt.alpha("#fbbf24", 0.14))
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.1)

                        PC3.Label {
                            id: statusText
                            anchors.centerIn: parent
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: root.personal ? "#c4b5fd" : (root.sessionPresent ? "#34d399" : "#fbbf24")
                            text: root.personal
                                ? i18n("Private · Incognito pending")
                                : (root.sessionPresent ? i18n("Connected") : i18n("Standalone · Not connected yet"))
                        }
                    }

                    Item { Layout.fillWidth: true }

                    PC3.ToolButton {
                        visible: root.outputEntries.length > 0
                        text: i18n("Clear")
                        font.pixelSize: 11
                        implicitHeight: 24
                        onClicked: root.clearOutput()
                    }

                    PC3.ToolButton {
                        icon.name: "zeroai-logo"
                        text: i18n("Open ZeroAI")
                        font.pixelSize: 11
                        implicitHeight: 24
                        onClicked: {
                            root.expanded = false;
                            root.openZeroAiApp();
                        }
                    }

                    PC3.ToolButton {
                        icon.name: "window-close-symbolic"
                        implicitWidth: 24
                        implicitHeight: 24
                        padding: 0
                        PC3.ToolTip.text: i18n("Close")
                        PC3.ToolTip.visible: hovered
                        onClicked: root.expanded = false
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    PC3.Label {
                        visible: root.outputEntries.length === 0
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 24, 360)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        opacity: 0.62
                        font.pixelSize: 12
                        text: i18n("Type a prompt above and press Enter or Ask to see text output here.")
                    }

                    PC3.ScrollView {
                        id: outputScroll
                        visible: root.outputEntries.length > 0
                        anchors.fill: parent
                        clip: true
                        contentWidth: availableWidth

                        ColumnLayout {
                            id: outputCol
                            width: outputScroll.availableWidth
                            spacing: 8

                            Repeater {
                                model: root.outputEntries

                                delegate: Rectangle {
                                    id: entryCard
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: cardCol.implicitHeight + 16
                                    radius: 8
                                    color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                                    border.width: 1
                                    border.color: entryCard.modelData.state === "error"
                                        ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.45)
                                        : (entryCard.modelData.state === "sent"
                                            ? Qt.alpha("#34d399", 0.32)
                                            : Qt.alpha(Kirigami.Theme.textColor, 0.10))

                                    ColumnLayout {
                                        id: cardCol
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            top: parent.top
                                            margins: 8
                                        }
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            PC3.Label {
                                                text: i18n("You")
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: "#c4b5fd"
                                            }
                                            Item { Layout.fillWidth: true }
                                            PC3.Label {
                                                text: entryCard.modelData.timestamp
                                                font.pixelSize: 10
                                                opacity: 0.55
                                            }
                                        }

                                        PC3.Label {
                                            Layout.fillWidth: true
                                            text: entryCard.modelData.prompt
                                            textFormat: Text.PlainText
                                            wrapMode: Text.Wrap
                                            font.pixelSize: 12
                                            opacity: 0.9
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 1
                                            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                        }

                                        PC3.Label {
                                            text: i18n("ZeroAI")
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: entryCard.modelData.state === "error"
                                                ? Kirigami.Theme.negativeTextColor
                                                : (entryCard.modelData.state === "sent" ? "#34d399" : "#fbbf24")
                                        }

                                        TextEdit {
                                            Layout.fillWidth: true
                                            readOnly: true
                                            selectByMouse: true
                                            textFormat: TextEdit.PlainText
                                            wrapMode: TextEdit.Wrap
                                            font.pixelSize: 12
                                            color: Kirigami.Theme.textColor
                                            text: entryCard.modelData.response
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// ZeroOS Workspaces overview (docs/os/components/zeroos-overview.md version 1; OS-199, OS-212,
// OS-231). A zero-width applet in the first display's status bar holds Meta+O; the spine's Spaces
// entry and the Space name in the bar open it through Plasma's "activate widget" route. It shows a
// full-screen layer on the active display (LayerShell overlay, V-SH87) with one card per Space:
// a 16:10 preview of that Space's windows (live PipeWire thumbnails when available, V-SH88, drawn
// rectangles otherwise), a caption, Active or the Space's key, and a footer with the privacy note
// and the layout preset. Personal's preview is always blurred (OS-231). A click switches Space;
// Escape or Close leaves. It writes nothing and runs no command (OS-64).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Effects
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.pipewire as PipeWire
import org.kde.layershell as LayerShell
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    /** Caption and privacy note of each Space, in KWin's desktop order (design section 2). */
    readonly property var spaceTexts: [
        { caption: i18n("Desktop and Zero"), privacy: i18n("Standard") },
        { caption: i18n("Code and terminals"), privacy: i18n("Standard") },
        { caption: i18n("Sources and notes"), privacy: i18n("Standard") },
        { caption: i18n("Artcraft"), privacy: i18n("Standard") },
        { caption: i18n("Private desk"), privacy: i18n("Private · blurred here") },
        { caption: i18n("Cloud desktop (RDP over the tailnet)"), privacy: i18n("Cloud: clipboard and files off") }
    ]
    /** True while the overview layer is shown. */
    property bool shown: false

    /** Shows or hides the overview layer. */
    function toggle() {
        if (!root.shown) {
            saved.sync();
        }
        root.shown = !root.shown;
    }

    /** Invokes one of KWin's own shortcuts; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("overview: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Translated name of a layout preset, as the status bar shows it. */
    function presetLabel(p) {
        return p === "organized" ? i18n("Organized") : p === "connected" ? i18n("Connected") : i18n("Traditional");
    }

    /** Rows of the task model whose window is on the Space with this id. */
    function windowsOn(spaceId) {
        const out = [];
        for (let i = 0; i < tasks.count; ++i) {
            const idx = tasks.makeModelIndex(i);
            if (!tasks.data(idx, TaskManager.AbstractTasksModel.IsWindow)) {
                continue;
            }
            const desks = tasks.data(idx, TaskManager.AbstractTasksModel.VirtualDesktops) || [];
            const onAll = tasks.data(idx, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops) === true;
            if (onAll || desks.indexOf(spaceId) >= 0) {
                out.push(i);
            }
        }
        return out;
    }

    // Meta+O activates the applet: it toggles the layer instead of a popup.
    activationTogglesExpanded: false
    Connections {
        target: Plasmoid
        function onActivated() { root.toggle(); }
    }

    // The applet takes no room in the bar.
    preferredRepresentation: compactRepresentation
    compactRepresentation: Item {
        Layout.minimumWidth: 0
        Layout.preferredWidth: 0
        Layout.maximumWidth: 0
    }
    fullRepresentation: Item {}

    TaskManager.VirtualDesktopInfo { id: spaces }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        activity: activities.currentActivity
        filterByActivity: true
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    /** Presets saved per Space id by org.zeroos.layoutengine (read only here). */
    Settings {
        id: saved
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/zeroos-layoutsrc"
        category: "Presets"
    }
    DBus.DBusServiceWatcher {
        id: sessionWatcher
        busType: DBus.BusType.Session
        watchedService: "org.zeroos.zeroai.Session1"
    }

    /** One window drawn inside a card's preview: a live thumbnail or a tinted rectangle. */
    component WindowPreview: Rectangle {
        id: wp
        /** Row of the task model. */
        property int row: -1
        /** Area of the screen the preview stands for, in screen pixels. */
        property rect screenArea: Qt.rect(0, 0, 1, 1)
        /** Model index of row. */
        readonly property var idx: tasks.makeModelIndex(row)
        /** The window's geometry on the screen. */
        readonly property rect geo: tasks.data(idx, TaskManager.AbstractTasksModel.Geometry) || Qt.rect(0, 0, 0, 0)
        readonly property real sx: parent ? parent.width / Math.max(1, screenArea.width) : 0
        readonly property real sy: parent ? parent.height / Math.max(1, screenArea.height) : 0
        x: (geo.x - screenArea.x) * sx
        y: (geo.y - screenArea.y) * sy
        width: Math.max(8, geo.width * sx)
        height: Math.max(6, geo.height * sy)
        radius: 3
        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
        clip: true
        TaskManager.ScreencastingRequest {
            id: cast
            uuid: {
                const ids = tasks.data(wp.idx, TaskManager.AbstractTasksModel.WinIdList);
                return root.shown && ids && ids.length ? String(ids[0]) : "";
            }
        }
        PipeWire.PipeWireSourceItem {
            id: live
            anchors.fill: parent
            nodeId: cast.nodeId
            visible: cast.nodeId > 0 && ready
        }
        Kirigami.Icon {
            visible: !live.visible
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.5
            height: width
            source: tasks.data(wp.idx, Qt.DecorationRole) || "applications-other"
        }
    }

    // The overview layer: full screen on the active display, above every window (V-SH87).
    Window {
        id: overlay
        visible: root.shown
        color: Qt.rgba(0, 0, 0, 0.55)
        flags: Qt.FramelessWindowHint
        LayerShell.Window.scope: "zeroos-overview"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                                   | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
        LayerShell.Window.wantsToBeOnActiveScreen: true

        Rectangle {
            id: panel
            anchors.centerIn: parent
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, Kirigami.Units.gridUnit * 72)
            height: content.implicitHeight + Kirigami.Units.gridUnit * 2
            radius: 10
            color: Kirigami.Theme.backgroundColor
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            focus: true
            Keys.onEscapePressed: root.shown = false

            ColumnLayout {
                id: content
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.gridUnit }
                spacing: Kirigami.Units.largeSpacing

                RowLayout {
                    Kirigami.Heading { level: 2; text: i18n("Workspaces") }
                    PC3.Label { text: i18n("· %1 Spaces · Keys Meta+1–5, Meta+7", spaces.desktopIds.length); opacity: 0.7; Layout.fillWidth: true }
                    PC3.Button {
                        text: i18n("ZeroAI  Meta+6")
                        icon.name: "zeroai-logo"
                        enabled: sessionWatcher.registered
                        // Until the Zero app exists, the overlay is ZeroAI's window (zeroai-session section 18).
                        onClicked: {
                            root.shown = false;
                            DBus.SessionBus.asyncCall({ service: "org.zeroos.zeroai.Session1", path: "/org/zeroos/zeroai/Intent",
                                                        iface: "org.zeroos.zeroai.Intent1", member: "Ask", arguments: [""] },
                                                      function() {}, function() {});
                        }
                    }
                    PC3.Button { text: i18n("Close  Esc"); icon.name: "window-close"; onClicked: root.shown = false }
                }

                RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Repeater {
                        model: spaces.desktopIds
                        delegate: Rectangle {
                            id: card
                            required property string modelData
                            required property int index
                            readonly property bool current: modelData === spaces.currentDesktop
                            readonly property bool privateSpace: index === 4
                            readonly property var texts: root.spaceTexts[index] || { caption: "", privacy: "" }
                            Layout.fillWidth: true
                            Layout.preferredHeight: cardColumn.implicitHeight + Kirigami.Units.largeSpacing * 2
                            radius: 8
                            color: Qt.alpha(Kirigami.Theme.textColor, current ? 0.08 : 0.04)
                            border.width: current ? 2 : 1
                            border.color: current ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.12)

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.kwinShortcut("Switch to Desktop " + (card.index + 1)); root.shown = false; }
                            }

                            ColumnLayout {
                                id: cardColumn
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.largeSpacing }
                                spacing: Kirigami.Units.smallSpacing

                                RowLayout {
                                    PC3.Label { text: (card.index + 1) + " / " + (spaces.desktopNames[card.index] || ""); font.bold: true; Layout.fillWidth: true }
                                    PC3.Label {
                                        // Spaces 1 to 5 use Meta+1 to Meta+5; Cloud uses Meta+7 (Meta+6 is the Zero app, OS-245).
                                        text: card.current ? i18n("Active") : "Meta+" + (card.index === 5 ? 7 : card.index + 1)
                                        color: card.current ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                                        opacity: card.current ? 1 : 0.6
                                        font: Kirigami.Theme.smallFont
                                    }
                                }
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: width * 10 / 16
                                    Rectangle {
                                        id: preview
                                        anchors.fill: parent
                                        radius: 6
                                        clip: true
                                        color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
                                        /** The screen area the preview stands for. */
                                        readonly property rect screenArea: {
                                            const s = overlay.screen;
                                            return s ? Qt.rect(s.virtualX, s.virtualY, s.width, s.height) : Qt.rect(0, 0, 1600, 900);
                                        }
                                        Repeater {
                                            model: root.shown ? root.windowsOn(card.modelData) : []
                                            delegate: WindowPreview {
                                                required property int modelData
                                                row: modelData
                                                screenArea: preview.screenArea
                                            }
                                        }
                                        PC3.Label {
                                            anchors.centerIn: parent
                                            visible: root.shown && root.windowsOn(card.modelData).length === 0
                                            text: i18n("No windows")
                                            opacity: 0.5
                                            font: Kirigami.Theme.smallFont
                                        }
                                        // Personal's windows are never readable here (OS-231).
                                        layer.enabled: card.privateSpace
                                        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48 }
                                    }
                                }
                                PC3.Label { text: card.texts.caption; elide: Text.ElideRight; Layout.fillWidth: true; opacity: 0.8 }
                                RowLayout {
                                    PC3.Label { text: card.texts.privacy; font: Kirigami.Theme.smallFont; opacity: 0.6; Layout.fillWidth: true }
                                    PC3.Label { text: root.presetLabel(String(saved.value(card.modelData, "traditional"))); font: Kirigami.Theme.smallFont; opacity: 0.6 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// ZeroOS layout engine controls (docs/os/components/zeroos-status-bar.md and zeroos-layouts.md,
// OS-38, OS-126). Drives the org.zeroos.layouts KWin script through the shortcuts it registers,
// over D-Bus from QML (no command runs, OS-64). KWin scripts cannot write configuration, so this
// plasmoid saves one preset per Space in ~/.config/zeroos-layoutsrc, a file shared by its
// instances on every display (OS-42), and re-sends the current Space's preset to the script on
// every Space change and whenever KWin (re)appears (V-SH55).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    /** The three presets, in display order (zeroos-layouts.md section 1). */
    readonly property var presets: ["traditional", "organized", "connected"]
    /** The current Space's saved preset, as last read from the shared file. */
    property string preset: "traditional"

    toolTipMainText: i18n("Layout engine")
    toolTipSubText: i18n("Preset: %1", presetLabel(preset))

    /** Translated name of a preset, for display only. */
    function presetLabel(p) {
        return p === "organized" ? i18n("Organized") : p === "connected" ? i18n("Connected") : i18n("Traditional");
    }

    /** The script's shortcut for a preset; fixed English names, never translated. */
    function presetShortcut(p) {
        return p === "organized" ? "ZeroOS Preset Organized"
             : p === "connected" ? "ZeroOS Preset Connected" : "ZeroOS Preset Traditional";
    }

    /** Invokes one of the layout script's shortcuts by name; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("layoutengine: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Presets saved per Space id in ~/.config/zeroos-layoutsrc, group [Presets]. */
    Settings {
        id: saved
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/zeroos-layoutsrc"
        category: "Presets"
    }

    TaskManager.VirtualDesktopInfo {
        id: spaces
        onCurrentDesktopChanged: root.reload()
    }

    /** The id of the current Space, the key of its saved preset. Read at call time: inside
     *  onCurrentDesktopChanged a property binding on it would still hold the previous Space. */
    function spaceId() {
        return String(spaces.currentDesktop);
    }

    /** Reads the current Space's saved preset and sends it to the script. Sending the same preset
     *  again changes nothing, so every instance may do it. */
    function reload() {
        saved.sync();   // pick up writes from the instances on other displays
        const p = String(saved.value(root.spaceId(), "traditional"));
        root.preset = root.presets.includes(p) ? p : "traditional";
        kwinShortcut(presetShortcut(root.preset));
    }

    /** Saves the owner's choice for the current Space and applies it; Organized also arranges the
     *  Space at once, as choosing it always did. */
    function choosePreset(p) {
        saved.setValue(root.spaceId(), p);
        saved.sync();
        root.preset = p;
        kwinShortcut(presetShortcut(p));
        if (p === "organized") {
            kwinShortcut("ZeroOS Grid");
        }
    }

    // After a KWin restart the script starts in Traditional again: re-send the saved preset.
    DBus.DBusServiceWatcher {
        busType: DBus.BusType.Session
        watchedService: "org.kde.KWin"
        onRegisteredChanged: if (registered) root.reload()
    }

    /** Sends the connect shortcut once the popup has closed, so the window under it is active
     *  again (OS-259). */
    Timer {
        id: connectLater
        interval: 250
        onTriggered: root.kwinShortcut("ZeroOS Toggle Group")
    }

    Component.onCompleted: reload()
    // Another display's instance may have changed the file: read it again when the popup opens.
    onExpandedChanged: if (root.expanded) root.reload()

    // The chip of status bar version 2 (section 17.1): an icon and the current Space's preset name.
    compactRepresentation: PC3.ToolButton {
        icon.name: "view-grid"
        text: root.presetLabel(root.preset)
        display: PC3.AbstractButton.TextBesideIcon
        Layout.minimumWidth: implicitWidth   // the panel would give a square, icon-only slot
        onClicked: root.expanded = !root.expanded
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 4; text: i18n("Layout engine") }

        PC3.Label { text: i18n("Layout presets"); opacity: 0.7 }
        RowLayout {
            Repeater {
                model: root.presets
                delegate: PC3.Button {
                    required property string modelData
                    text: root.presetLabel(modelData)
                    checkable: true
                    checked: root.preset === modelData
                    onClicked: root.choosePreset(modelData)
                }
            }
        }
        PC3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            text: root.preset === "organized" ? i18n("New and closed windows re-arrange this Space in a grid.")
                : root.preset === "connected" ? i18n("New windows join this Space's group: they raise and minimise together.")
                : i18n("Windows open and stay where you put them.")
        }

        PC3.Label { text: i18n("Arrange now"); opacity: 0.7 }
        RowLayout {
            PC3.Button { icon.name: "view-split-left-right"; text: i18n("Split"); onClicked: root.kwinShortcut("ZeroOS Split") }
            PC3.Button { icon.name: "view-grid"; text: i18n("Grid"); onClicked: root.kwinShortcut("ZeroOS Grid") }
            PC3.Button { icon.name: "window-duplicate"; text: i18n("Overlap"); onClicked: root.kwinShortcut("ZeroOS Overlap") }
        }
        RowLayout {
            PC3.Button { icon.name: "view-split-left-right"; text: i18n("Master-Stack"); onClicked: root.kwinShortcut("ZeroOS Master-Stack") }
            PC3.Button { icon.name: "zoom-fit-best"; text: i18n("Focus"); onClicked: root.kwinShortcut("ZeroOS Focus") }
        }

        PC3.Button {
            icon.name: "link"
            text: i18n("Connect or disconnect the active window")
            onClicked: { root.expanded = false; connectLater.restart(); }
        }
        PC3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.6
            font: Kirigami.Theme.smallFont
            text: i18n("Shortcuts: Meta+Alt+S split, Meta+Alt+G grid, Meta+Alt+O overlap, Meta+Alt+M master-stack, Meta+Alt+F focus, Meta+Alt+C connect. KWin's own snapping and tiling (drag to an edge, Meta+T) stay available.")
        }
    }
}

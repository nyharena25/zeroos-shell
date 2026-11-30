// ZeroOS navigation spine (docs/os/components/zeroos-spine.md, version 2, OS-74, OS-188).
// Collapsed: an icon rail in a vertical panel. Expanded: a popup with titles and subtitles.
// Every entry opens a native Plasma or KWin surface through a fixed public route: a kglobalaccel
// shortcut over D-Bus, Dolphin's FileManager1 service, or KCMLauncher. No command runs (OS-64).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kcmutils as KCMUtils

PlasmoidItem {
    id: root

    /** kglobalaccel component paths the spine may invoke (design section 4). */
    readonly property string kwinComponent: "/component/kwin"
    readonly property string monitorComponent: "/component/org_kde_plasma_systemmonitor_desktop"

    /** The six fixed entries (design section 1). `route` names how open() reaches the target:
     *  "shortcut" (kglobalaccel component and shortcut name), "folders" (Dolphin through
     *  FileManager1) or "settings" (KCMLauncher). */
    readonly property var entries: [
        { key: "home",     icon: "home",     title: i18n("Home"),     subtitle: i18n("Main desktop"),
          route: "shortcut", component: kwinComponent, shortcut: "Switch to Desktop 1" },
        { key: "spaces",   icon: "spaces",   title: i18n("Spaces"),   subtitle: i18n("Environments and contexts"),
          route: "shortcut", component: kwinComponent, shortcut: "Overview" },
        { key: "library",  icon: "library",  title: i18n("Library"),  subtitle: i18n("Apps, files and resources"),
          route: "folders" },
        { key: "activity", icon: "activity", title: i18n("Activity"), subtitle: i18n("Running processes"),
          route: "shortcut", component: monitorComponent, shortcut: "processes" },
        { key: "system",   icon: "system",   title: i18n("System"),   subtitle: i18n("Hardware and monitoring"),
          route: "shortcut", component: monitorComponent, shortcut: "overview" },
        { key: "settings", icon: "settings", title: i18n("Settings"), subtitle: i18n("ZeroOS and system settings"),
          route: "settings" }
    ]

    // Home is active while the first virtual desktop (the Home space, OS-39) is current.
    TaskManager.VirtualDesktopInfo { id: desktops }
    /** The key of the highlighted entry: "home" on desktop 1, otherwise none. */
    readonly property string activeKey:
        desktops.desktopIds.length > 0 && desktops.currentDesktop === desktops.desktopIds[0] ? "home" : ""

    /** Sends one fixed D-Bus call; failures go to the journal (design section 13). */
    function call(message, label) {
        DBus.SessionBus.asyncCall(message, function() {}, function(reply) {
            console.warn("spine: " + label + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** The URL of the owner's home folder, which Library opens. */
    readonly property string homeUrl: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString()

    /** The package URL of a spine icon, with or without its "spine-" prefix. */
    function iconUrl(name) { return Qt.resolvedUrl("../icons/" + (name.startsWith("spine-") ? name : "spine-" + name) + ".svg"); }

    component LineIcon: Kirigami.Icon {
        property bool lit: false
        isMask: true
        color: lit ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
        implicitWidth: Kirigami.Units.iconSizes.smallMedium
        implicitHeight: implicitWidth
    }

    /** Opens an entry through its route and collapses the popup. */
    function open(entry) {
        root.expanded = false;
        switch (entry.route) {
        case "shortcut":
            call({ service: "org.kde.kglobalaccel", path: entry.component,
                   iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                   arguments: [entry.shortcut] }, entry.key);
            break;
        case "folders":
            // No explicit signature: the module then sends (as, s) as ShowFolders expects.
            call({ service: "org.freedesktop.FileManager1", path: "/org/freedesktop/FileManager1",
                   iface: "org.freedesktop.FileManager1", member: "ShowFolders",
                   arguments: [[root.homeUrl], ""] }, entry.key);
            break;
        case "settings":
            KCMUtils.KCMLauncher.openSystemSettings("");
            break;
        }
    }

    component ActiveBar: Rectangle {
        width: 3
        radius: 1.5
        color: Kirigami.Theme.highlightColor
    }

    compactRepresentation: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight

        PC3.ToolButton {
            Layout.alignment: Qt.AlignHCenter
            contentItem: LineIcon { source: root.iconUrl(root.expanded ? "spine-collapse" : "spine-expand"); opacity: 0.7 }
            onClicked: root.expanded = !root.expanded
            PC3.ToolTip.text: root.expanded ? i18n("Collapse") : i18n("Expand")
            PC3.ToolTip.visible: hovered
        }

        Repeater {
            model: root.entries
            delegate: PC3.ToolButton {
                required property var modelData
                Layout.alignment: Qt.AlignHCenter
                id: railButton
                readonly property bool lit: root.activeKey === modelData.key
                contentItem: LineIcon { source: root.iconUrl(railButton.modelData.icon); lit: railButton.lit }
                // Active: a soft violet tint and a bar on the left, not a filled button.
                background: Rectangle {
                    radius: Kirigami.Units.cornerRadius
                    color: railButton.lit ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
                         : railButton.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent"
                }
                onClicked: root.open(modelData)
                PC3.ToolTip.text: modelData.title + " — " + modelData.subtitle
                PC3.ToolTip.visible: hovered
                ActiveBar {
                    visible: railButton.lit
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    height: parent.height * 0.6
                }
            }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Kirigami.Icon { source: "zeroos-logo"; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: width }
            Kirigami.Heading { level: 4; text: "ZeroOS"; Layout.fillWidth: true }
        }
        Kirigami.Separator { Layout.fillWidth: true }

        Repeater {
            model: root.entries
            delegate: PC3.ItemDelegate {
                id: row
                required property var modelData
                Layout.fillWidth: true
                highlighted: root.activeKey === modelData.key
                onClicked: root.open(modelData)
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    LineIcon {
                        source: root.iconUrl(row.modelData.icon)
                        lit: root.activeKey === row.modelData.key
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }
                    ColumnLayout {
                        spacing: 0
                        PC3.Label { text: row.modelData.title; font.weight: Font.DemiBold }
                        PC3.Label { text: row.modelData.subtitle; opacity: 0.65; font: Kirigami.Theme.smallFont }
                    }
                }
            }
        }
    }
}

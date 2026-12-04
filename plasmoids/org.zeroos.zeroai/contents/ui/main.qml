// ZeroAI status pill (docs/os/components/zeroos-status-bar.md version 2, section 17.1; OS-65).
// It shows "ZeroAI" with a status dot and only watches whether a process owns
// org.zeroos.zeroai.Session1 on the session bus: absent, grey dot ("ZeroAI off" in the tooltip);
// present, green dot ("core unavailable" until the core exists, P2). The red "stopped" dot needs
// the session's status messages and comes with them in P2. No command runs from this plasmoid (OS-64):
// the bus is watched and called through Plasma's QML D-Bus module (V-SH14 passed, OS-186).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    /** The bus name zeroai-session owns (AG-133). */
    readonly property string busName: "org.zeroos.zeroai.Session1"
    /** True while a process owns busName. */
    readonly property bool sessionPresent: watcher.registered

    toolTipMainText: "ZeroAI"
    toolTipSubText: sessionPresent ? i18n("Core unavailable") : i18n("ZeroAI off")

    DBus.DBusServiceWatcher {
        id: watcher
        busType: DBus.BusType.Session
        watchedService: root.busName
    }

    /** Opens KRunner, the intent surface (AG-35), through its D-Bus interface. */
    function openIntentSurface() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.krunner",
            path: "/App",
            iface: "org.kde.krunner.App",
            member: "display"
        }, function() {}, function(reply) {
            // The module passes the failed reply; its message is in reply.error.
            console.warn("KRunner: " + (reply.error ? reply.error.message : reply));
        });
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: pill.implicitWidth + Kirigami.Units.largeSpacing * 2
        onClicked: root.expanded = !root.expanded

        // Thin separator before this group (status bar version 2, section 17.1).
        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        }
        RowLayout {
            id: pill
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.smallSpacing * 2
                Layout.preferredHeight: Layout.preferredWidth
                radius: Layout.preferredWidth / 2
                color: root.sessionPresent ? "#34d399" : Kirigami.Theme.disabledTextColor
            }
            Kirigami.Icon {
                source: "zeroai-logo"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            PC3.Label { text: "ZeroAI" }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 3; text: "ZeroAI" }
        PC3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.sessionPresent
                ? i18n("Zero's session is running; the core is not available yet.")
                : i18n("ZeroAI is off. The desktop works without it.")
        }
        PC3.Button {
            icon.name: "search"
            text: i18n("Open intent surface")
            onClicked: { root.expanded = false; root.openIntentSurface(); }
        }
    }
}

// ZeroOS Spaces indicator (docs/os/components/zeroos-status-bar.md version 2, section 17.1;
// OS-39, OS-73, OS-212, OS-221): Spaces are KWin virtual desktops. Click a dot to switch, scroll to
// move between Spaces, click the Space's name to open the Workspaces overview. With the setting
// role=brand the same package draws the ZeroOS button, which switches to Home. Everything goes
// through KWin's own shortcuts over D-Bus from QML; no command runs (OS-64, OS-186).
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
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: spaces }
    /** Position of the current Space in KWin's desktop list, or -1. */
    readonly property int currentIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    /** Name of the current Space. */
    readonly property string currentName: currentIndex >= 0 ? spaces.desktopNames[currentIndex] : ""
    /** True when this instance is the ZeroOS button (setting role=brand). */
    readonly property bool brand: Plasmoid.configuration.role === "brand"

    toolTipMainText: root.brand ? i18n("ZeroOS") : i18n("Spaces")
    toolTipSubText: root.brand ? i18n("Go to Home (Meta+1)") : root.currentName

    /** Invokes one of KWin's own shortcuts by name; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("spaces: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    /** Opens the Workspaces overview: one fixed, read-only script asks Plasma for the
     *  org.zeroos.overview applet of the first display's bar, then Plasma's own "activate widget"
     *  shortcut toggles it, as Meta+O does (zeroos-overview.md). Without that applet, KWin's
     *  Overview effect opens instead (zeroos-status-bar.md section 17.4). */
    function openOverview() {
        const script = 'var p=panels().filter(function(p){return p.location=="top"&&p.screen==0})[0];'
                     + 'var w=p?p.widgets("org.zeroos.overview")[0]:null; print(w?w.id:"")';
        DBus.SessionBus.asyncCall({ service: "org.kde.plasmashell", path: "/PlasmaShell", iface: "org.kde.PlasmaShell",
                                    member: "evaluateScript", arguments: [script] }, function(reply) {
            const id = String(reply && reply.value !== undefined ? reply.value : reply).trim();
            if (id.length === 0) {
                root.kwinShortcut("Overview");
                return;
            }
            DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/plasmashell",
                                        iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                        arguments: ["activate widget " + id] }, function() {}, function() {});
        }, function() { root.kwinShortcut("Overview"); });
    }

    fullRepresentation: root.brand ? brandButton : spacesRow

    /** The ZeroOS button: the mark and "ZeroOS"; a click switches to Home (OS-221). */
    Component {
        id: brandButton
        MouseArea {
            Layout.minimumWidth: brandRow.implicitWidth
            onClicked: root.kwinShortcut("Switch to Desktop 1")
            RowLayout {
                id: brandRow
                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: "zeroos-logo"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                PC3.Label { text: "ZeroOS"; font.weight: Font.DemiBold }
            }
        }
    }

    /** The dots and the current Space's number and name. */
    Component {
        id: spacesRow
        MouseArea {
        Layout.minimumWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => root.kwinShortcut(wheel.angleDelta.y < 0 ? "Switch to Next Desktop" : "Switch to Previous Desktop")

        // Thin separator before this group (status bar version 2, section 17.1).
        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        }
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing

            Row {
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: spaces.desktopIds.length
                    delegate: Rectangle {
                        id: dot
                        required property int index
                        readonly property bool current: index === root.currentIndex
                        anchors.verticalCenter: parent.verticalCenter
                        width: current ? Kirigami.Units.gridUnit : Kirigami.Units.smallSpacing * 2
                        height: Kirigami.Units.smallSpacing * 2
                        radius: height / 2
                        color: current ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)
                        Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -Kirigami.Units.smallSpacing
                            onClicked: root.kwinShortcut("Switch to Desktop " + (dot.index + 1))
                        }
                        PC3.ToolTip.text: spaces.desktopNames[dot.index] || ""
                    }
                }
            }
            PC3.Label {
                text: root.currentIndex >= 0 ? i18n("%1 / %2", root.currentIndex + 1, root.currentName) : ""
                opacity: 0.85
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openOverview()
                }
            }
        }
        }
    }
}

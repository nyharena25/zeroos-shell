// ZeroOS Spaces indicator (docs/os/components/zeroos-status-bar.md, OS-39, OS-73): Spaces are
// KWin virtual desktops. Click a dot to switch; scroll to move between Spaces. Switching invokes
// KWin's own shortcuts over D-Bus from QML; no command runs (OS-64, OS-186).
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

    toolTipMainText: i18n("Spaces")
    toolTipSubText: currentName

    /** Invokes one of KWin's own shortcuts by name; failures go to the journal. */
    function kwinShortcut(name) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/component/kwin",
                                    iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                                    arguments: [name] }, function() {}, function(reply) {
            console.warn("spaces: " + name + " failed: " + (reply.error ? reply.error.message : reply));
        });
    }

    fullRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => root.kwinShortcut(wheel.angleDelta.y < 0 ? "Switch to Next Desktop" : "Switch to Previous Desktop")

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
            PC3.Label { text: root.currentName; opacity: 0.85 }
        }
    }
}

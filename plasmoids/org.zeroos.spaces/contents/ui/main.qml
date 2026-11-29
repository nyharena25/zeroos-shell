// ZeroOS Spaces indicator (docs/os/05, OS-39): Spaces are KWin virtual desktops.
// Click a dot to switch; scroll to move between Spaces. Switching uses KWin's own shortcuts.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: spaces }
    readonly property int currentIndex: spaces.desktopIds.indexOf(spaces.currentDesktop)
    readonly property string currentName: currentIndex >= 0 ? spaces.desktopNames[currentIndex] : ""

    toolTipMainText: i18n("Spaces")
    toolTipSubText: currentName

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source) => disconnectSource(source)
    }
    function kwinShortcut(name) {
        runner.connectSource("dbus-send --session --type=method_call --dest=org.kde.kglobalaccel "
            + "/component/kwin org.kde.kglobalaccel.Component.invokeShortcut string:'" + name + "'");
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
                            onClicked: root.kwinShortcut("Switch to Desktop " + (parent.index + 1))
                        }
                        PC3.ToolTip.text: spaces.desktopNames[index] || ""
                    }
                }
            }
            PC3.Label { text: root.currentName; opacity: 0.85 }
        }
    }
}

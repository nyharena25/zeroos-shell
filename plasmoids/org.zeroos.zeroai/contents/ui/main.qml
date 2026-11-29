// ZeroAI status pill (docs/os/05, AG-35). It reports only what it can check: whether a process
// owns org.zeroos.ZeroAI on the session bus. Until the core exists (P2) that is "unavailable".
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property string busName: "org.zeroos.ZeroAI"
    property bool available: false
    property bool checked: false

    readonly property string probe: "dbus-send --session --print-reply --dest=org.freedesktop.DBus "
        + "/org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:" + busName

    toolTipMainText: "ZeroAI"
    toolTipSubText: available ? i18n("Running") : i18n("Unavailable: Zero's core is not running")

    P5Support.DataSource {
        id: probeSource
        engine: "executable"
        interval: 10000
        connectedSources: [root.probe]
        onNewData: (source, data) => {
            root.available = (data["stdout"] || "").indexOf("boolean true") >= 0;
            root.checked = true;
        }
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source) => disconnectSource(source)
        function run(cmd) { connectSource(cmd); }
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: pill.implicitWidth
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: pill
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.smallSpacing * 2
                Layout.preferredHeight: Layout.preferredWidth
                radius: Layout.preferredWidth / 2
                color: root.available ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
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
            text: !root.checked ? i18n("Checking…")
                : root.available ? i18n("Zero's core is running.")
                : i18n("Zero's core is not running. The desktop works without it; Zero's features return when the core is installed.")
        }
        PC3.Button {
            icon.name: "search"
            text: i18n("Open intent surface")
            onClicked: { root.expanded = false; runner.run("krunner"); }
        }
    }
}

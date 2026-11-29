// ZeroOS navigation spine (docs/os/05, OS-38). Collapsed: an icon rail in a vertical panel.
// Expanded: a popup with titles and subtitles. Every entry opens a native Plasma or KWin surface
// through a fixed command; nothing here runs arbitrary input.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    function kwinShortcut(name) {
        return "dbus-send --session --type=method_call --dest=org.kde.kglobalaccel /component/kwin "
             + "org.kde.kglobalaccel.Component.invokeShortcut string:'" + name + "'";
    }

    readonly property var entries: [
        { key: "home",     icon: "home",     title: i18n("Home"),     subtitle: i18n("Main desktop"),
          command: kwinShortcut("Switch to Desktop 1") },
        { key: "spaces",   icon: "spaces",   title: i18n("Spaces"),   subtitle: i18n("Environments and contexts"),
          command: kwinShortcut("Overview") },
        { key: "library",  icon: "library",  title: i18n("Library"),  subtitle: i18n("Apps, files and resources"),
          command: "dolphin" },
        { key: "activity", icon: "activity", title: i18n("Activity"), subtitle: i18n("Running processes"),
          command: "plasma-systemmonitor --page-name Processes" },
        { key: "system",   icon: "system",   title: i18n("System"),   subtitle: i18n("Hardware and monitoring"),
          command: "plasma-systemmonitor --page-name Overview" },
        { key: "settings", icon: "settings", title: i18n("Settings"), subtitle: i18n("ZeroOS and system settings"),
          command: "systemsettings" }
    ]

    // Home is active while the first virtual desktop (the Home space, OS-39) is current.
    TaskManager.VirtualDesktopInfo { id: desktops }
    readonly property string activeKey:
        desktops.desktopIds.length > 0 && desktops.currentDesktop === desktops.desktopIds[0] ? "home" : ""

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source) => disconnectSource(source)
        function run(cmd) { connectSource(cmd); }
    }

    function iconUrl(name) { return Qt.resolvedUrl("../icons/" + (name.startsWith("spine-") ? name : "spine-" + name) + ".svg"); }

    component LineIcon: Kirigami.Icon {
        property bool lit: false
        isMask: true
        color: lit ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
        implicitWidth: Kirigami.Units.iconSizes.smallMedium
        implicitHeight: implicitWidth
    }

    function open(entry) {
        root.expanded = false;
        runner.run(entry.command);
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
                contentItem: LineIcon { source: root.iconUrl(modelData.icon); lit: railButton.lit }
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
                required property var modelData
                Layout.fillWidth: true
                highlighted: root.activeKey === modelData.key
                onClicked: root.open(modelData)
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    LineIcon {
                        source: root.iconUrl(modelData.icon)
                        lit: root.activeKey === modelData.key
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    }
                    ColumnLayout {
                        spacing: 0
                        PC3.Label { text: modelData.title; font.weight: Font.DemiBold }
                        PC3.Label { text: modelData.subtitle; opacity: 0.65; font: Kirigami.Theme.smallFont }
                    }
                }
            }
        }
    }
}

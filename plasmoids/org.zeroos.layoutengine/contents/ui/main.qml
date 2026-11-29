// ZeroOS layout engine controls (docs/os/05, OS-38). Drives the org.zeroos.layouts KWin script
// through the shortcuts it registers; the windows stay under the owner's control.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // The KWin script starts in Traditional; this mirrors the last preset chosen here.
    property string preset: "traditional"

    toolTipMainText: i18n("Layout engine")
    toolTipSubText: i18n("Preset: %1", presetLabel(preset))

    function presetLabel(p) {
        return p === "organized" ? i18n("Organized") : p === "connected" ? i18n("Connected") : i18n("Traditional");
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source) => disconnectSource(source)
    }
    function kwinShortcut(name) {
        runner.connectSource("dbus-send --session --type=method_call --dest=org.kde.kglobalaccel "
            + "/component/kwin org.kde.kglobalaccel.Component.invokeShortcut string:'" + name + "'");
    }
    function choosePreset(p) {
        root.preset = p;
        kwinShortcut("ZeroOS Preset " + presetLabel(p));
    }

    compactRepresentation: PC3.ToolButton {
        icon.name: "view-grid"
        onClicked: root.expanded = !root.expanded
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 4; text: i18n("Layout engine") }

        PC3.Label { text: i18n("Layout presets"); opacity: 0.7 }
        RowLayout {
            Repeater {
                model: ["traditional", "organized", "connected"]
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

        PC3.Button {
            icon.name: "link"
            text: i18n("Connect or disconnect the active window")
            onClicked: { root.expanded = false; root.kwinShortcut("ZeroOS Toggle Group"); }
        }
        PC3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.6
            font: Kirigami.Theme.smallFont
            text: i18n("Shortcuts: Meta+Alt+S split, Meta+Alt+G grid, Meta+Alt+O overlap, Meta+Alt+C connect. KWin's own snapping and tiling (drag to an edge, Meta+T) stay available.")
        }
    }
}

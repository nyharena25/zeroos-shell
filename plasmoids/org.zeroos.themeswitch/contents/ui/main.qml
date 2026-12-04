// ZeroOS theme switcher (docs/os/components/zeroos-status-bar.md version 2, section 17.2, and
// zeroos-theme.md section 17.3; OS-211, OS-224). Shows a swatch and the short name of the current
// ZeroOS theme. Plasma offers no way to apply a global theme without running a program (V-SH60
// failed on 2026-12-04), so a click, or Meta+T, opens System Settings on its Global Theme page,
// the fallback the theme design sets. The current theme is recognised by the panel background
// colour of its Plasma style, which differs between the four themes. No command runs (OS-64).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

PlasmoidItem {
    id: root

    /** The four themes by the background colour of their Plasma style (theme section 17.2):
     *  short name shown in the bar and swatch colour. */
    readonly property var themes: ({
        "#13161e": { name: i18n("Carbon"), swatch: "#8b5cf6" },
        "#ffffff": { name: i18n("Alabaster"), swatch: "#111827" },
        "#141e2c": { name: i18n("Arctic"), swatch: "#38bdf8" },
        "#181628": { name: i18n("Obsidian"), swatch: "#a78bfa" }
    })
    /** The current theme's entry, or null when the theme is not a ZeroOS one. */
    readonly property var current: themes[String(Kirigami.Theme.backgroundColor).toLowerCase()] || null

    /** Opens System Settings on the Global Theme page (the V-SH60 fallback). */
    function openGlobalThemePage() {
        KCMUtils.KCMLauncher.openSystemSettings("kcm_lookandfeel");
    }

    // Meta+T (OS-199) activates the applet; it opens the page instead of an empty popup.
    activationTogglesExpanded: false
    Connections {
        target: Plasmoid
        function onActivated() { root.openGlobalThemePage(); }
    }

    preferredRepresentation: compactRepresentation
    toolTipMainText: i18n("Theme")
    toolTipSubText: root.current ? i18n("%1. Click or Meta+T to change it in System Settings.", root.current.name)
                                 : i18n("Not a ZeroOS theme. Click or Meta+T to change it in System Settings.")

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
        onClicked: root.openGlobalThemePage()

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
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.smallSpacing * 2.5
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: root.current ? root.current.swatch : Kirigami.Theme.disabledTextColor
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
            }
            PC3.Label { text: root.current ? root.current.name : i18n("Theme"); opacity: 0.85 }
        }
    }

    fullRepresentation: Item {}
}

// The headline of a Home widget (zeroos-spacedesk.md section 18.1, style of the ZeroOS card):
// a bold line, a muted line under it, and an optional purple accent button at the right.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

RowLayout {
    id: hero

    /** Bold headline. */
    property string title
    /** Muted line under the headline. */
    property string subtitle: ""
    /** Text of the accent button; no button when empty. */
    property string action: ""
    /** Package URL of the accent button's mask icon, or "". */
    property string actionIcon: ""
    /** False to show the button dimmed and unclickable. */
    property bool actionEnabled: true
    /** Tooltip of the button while disabled. */
    property string disabledTip: ""
    /** Emitted when the accent button is clicked. */
    signal triggered()

    Layout.fillWidth: true
    spacing: 10

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        PC3.Label { text: hero.title; font.pixelSize: 16; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
        PC3.Label { visible: text.length > 0; text: hero.subtitle; font.pixelSize: 11; opacity: 0.6; elide: Text.ElideRight; Layout.fillWidth: true }
    }
    Rectangle {
        visible: hero.action.length > 0
        implicitWidth: actionRow.implicitWidth + 22
        implicitHeight: 30
        radius: 8
        opacity: hero.actionEnabled ? (actionArea.containsMouse ? 1.0 : 0.94) : 0.5
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#8b5cf6" }
            GradientStop { position: 1.0; color: "#7c3aed" }
        }
        RowLayout {
            id: actionRow
            anchors.centerIn: parent
            spacing: 6
            Kirigami.Icon {
                visible: hero.actionIcon.length > 0
                source: hero.actionIcon
                isMask: true
                color: "#ffffff"
                Layout.preferredWidth: 13
                Layout.preferredHeight: 13
            }
            PC3.Label { text: hero.action; color: "#ffffff"; font.pixelSize: 12; font.bold: true }
        }
        MouseArea {
            id: actionArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: hero.actionEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: hero.triggered()
        }
        PC3.ToolTip.visible: actionArea.containsMouse && !hero.actionEnabled && hero.disabledTip.length > 0
        PC3.ToolTip.text: hero.disabledTip
    }
}

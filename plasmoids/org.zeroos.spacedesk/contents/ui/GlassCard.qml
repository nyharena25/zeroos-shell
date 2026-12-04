// A Home widget (zeroos-spacedesk.md section 18.1, OS-255): a see-through glass card the owner
// drags by its header. It follows the pointer, then settles with a short ease inside the canvas,
// and reports where it settled so the position can be saved. A spotlight brings it to the front,
// grows it by 15 % and lights its border for a few seconds.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Rectangle {
    id: card

    /** Widget name, as saved in the configuration ("music", "weather", ...). */
    property string name
    /** Title in the header. */
    property string title
    /** Icon in the header. */
    property string iconName: "zeroos-logo"
    /** True while the spotlight is on this widget. */
    property bool spotlit: false
    /** Body items. */
    default property alias content: body.data
    /** Emitted when the owner dropped the card at a new place (canvas coordinates). */
    signal moved(real x, real y)

    width: Kirigami.Units.gridUnit * 18
    implicitHeight: header.height + body.implicitHeight + Kirigami.Units.largeSpacing * 2
    height: implicitHeight
    radius: 12
    color: Qt.alpha(Kirigami.Theme.backgroundColor, spotlit ? 0.88 : 0.65)
    Behavior on color { ColorAnimation { duration: 260 } }
    border.width: spotlit ? 2 : 1
    border.color: spotlit ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.18)
    scale: spotlit ? 1.15 : (hover.hovered ? 1.01 : 1)
    z: spotlit ? 100 : (drag.active ? 50 : 1)
    transformOrigin: Item.Center

    Behavior on x { enabled: !drag.active; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !drag.active; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    Behavior on border.color { ColorAnimation { duration: 260 } }

    // Soft shadow under the glass.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        anchors.topMargin: 3
        z: -1
        radius: card.radius + 1
        color: Qt.rgba(0, 0, 0, 0.22)
    }
    // Accent glow while spotlit.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -6
        z: -2
        radius: card.radius + 6
        color: "transparent"
        border.width: 6
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, card.spotlit ? 0.35 : 0)
        Behavior on border.color { ColorAnimation { duration: 260 } }
    }

    HoverHandler { id: hover }

    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 34
        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            Kirigami.Icon { source: card.iconName; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
            PC3.Label { text: card.title; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
            Kirigami.Icon { source: "transform-move"; opacity: hover.hovered ? 0.5 : 0; Layout.preferredWidth: 14; Layout.preferredHeight: 14 }
        }
        DragHandler {
            id: drag
            target: card
            cursorShape: Qt.ClosedHandCursor
            onActiveChanged: {
                if (active || !card.parent) {
                    return;
                }
                const nx = Math.max(0, Math.min(card.parent.width - card.width, card.x));
                const ny = Math.max(0, Math.min(card.parent.height - card.height, card.y));
                card.x = nx;
                card.y = ny;
                card.moved(nx, ny);
            }
        }
    }

    ColumnLayout {
        id: body
        anchors { left: parent.left; right: parent.right; top: header.bottom; margins: Kirigami.Units.largeSpacing; topMargin: 0 }
        spacing: Kirigami.Units.smallSpacing
    }
}

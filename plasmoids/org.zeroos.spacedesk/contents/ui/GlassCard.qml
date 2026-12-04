// A Home widget (zeroos-spacedesk.md section 18.1, OS-255): a see-through glass card the owner
// drags by its header. It follows the pointer, then settles with a short ease inside the canvas,
// and reports where it settled so the position can be saved. A spotlight brings it to the front,
// grows it by 15 % and lights its border for a few seconds.
pragma ComponentBehavior: Bound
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
    /** Optional muted subtitle shown next to the title. */
    property string subtitle: ""
    /** Fallback icon name in the header. */
    property string iconName: "zeroos-logo"
    /** Optional monochrome outline SVG URL for the header badge. */
    property string iconSource: ""
    /** True while the spotlight is on this widget. */
    property bool spotlit: false
    /** Body items. */
    default property alias content: body.data
    /** Emitted when the owner dropped the card at a new place (canvas coordinates). */
    signal moved(real x, real y)
    /** Emitted when the owner clicks the close button to hide the widget. */
    signal closed()

    width: 356
    implicitHeight: header.height + 1 + body.implicitHeight + 26
    height: implicitHeight
    radius: 14
    color: Qt.alpha(Kirigami.Theme.backgroundColor, spotlit ? 0.84 : 0.50)
    Behavior on color { ColorAnimation { duration: 260 } }
    border.width: spotlit ? 2 : 1
    border.color: spotlit
        ? Kirigami.Theme.highlightColor
        : Qt.alpha(Kirigami.Theme.textColor, hover.hovered ? 0.22 : 0.13)
    scale: spotlit ? 1.15 : (hover.hovered ? 1.008 : 1)
    z: spotlit ? 100 : (drag.active ? 50 : 1)
    transformOrigin: Item.Center

    Behavior on x { enabled: !drag.active; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !drag.active; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    Behavior on border.color { ColorAnimation { duration: 260 } }

    // Subtle frosted top sheen clipped to the card's rounded corners.
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        clip: true
        color: "transparent"
        z: 0
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 56
            radius: card.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Accent rim glow while spotlit.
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
        height: 38

        Item {
            id: dragZone
            anchors { fill: parent; rightMargin: 36 }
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

        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 6
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.14)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: card.iconSource.length > 0 ? card.iconSource : card.iconName
                    isMask: card.iconSource.length > 0
                    color: Kirigami.Theme.highlightColor
                }
            }

            PC3.Label {
                text: card.title
                font.bold: true
                font.pixelSize: 13
                elide: Text.ElideRight
            }

            PC3.Label {
                visible: card.subtitle.length > 0
                text: "· " + card.subtitle
                font.pixelSize: 11
                opacity: 0.56
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Item {
                visible: card.subtitle.length === 0
                Layout.fillWidth: true
            }

            Rectangle {
                id: closeBtn
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: 6
                opacity: (hover.hovered || closeArea.containsMouse) ? 0.9 : 0.3
                color: closeArea.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.12) : "transparent"
                Behavior on opacity { NumberAnimation { duration: 140 } }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    source: Qt.resolvedUrl("../icons/w-close.svg")
                    isMask: true
                    color: Kirigami.Theme.textColor
                }

                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.closed()
                }
            }
        }
    }

    Rectangle {
        id: headerDivider
        anchors { left: parent.left; right: parent.right; top: header.bottom }
        height: 1
        color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
    }

    ColumnLayout {
        id: body
        anchors { left: parent.left; right: parent.right; top: headerDivider.bottom; margins: 14; topMargin: 12 }
        spacing: 10
    }
}

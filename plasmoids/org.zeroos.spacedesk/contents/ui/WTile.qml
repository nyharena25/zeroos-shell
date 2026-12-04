// An inner tile of a Home widget (style of the ZeroOS card's task and Space tiles): a rounded,
// faintly filled box with a hairline border. A clickable tile lights up in the accent colour on
// hover and emits clicked(). Body items go in the default slot, laid out in a row.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: tile

    /** True when the tile reacts to the pointer and emits clicked(). */
    property bool clickable: false
    /** Body items, laid out in a row with 10 px margins. */
    default property alias content: row.data
    /** Emitted when a clickable tile is clicked. */
    signal clicked()

    Layout.fillWidth: true
    implicitHeight: Math.max(34, row.implicitHeight + 16)
    radius: 10
    color: tile.clickable && area.containsMouse ? Qt.alpha(Kirigami.Theme.highlightColor, 0.14) : Qt.alpha(Kirigami.Theme.textColor, 0.04)
    border.width: 1
    border.color: tile.clickable && area.containsMouse ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.09)
    Behavior on color { ColorAnimation { duration: 140 } }
    Behavior on border.color { ColorAnimation { duration: 140 } }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: tile.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
    RowLayout {
        id: row
        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
        spacing: 8
    }
}

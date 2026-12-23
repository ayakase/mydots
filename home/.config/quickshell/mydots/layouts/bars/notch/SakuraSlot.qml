// SakuraSlot.qml — a hoverable cluster inside a sakura pod.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Rectangle {
    id: slot

    property alias spacing: row.spacing

    signal clicked(var mouse)
    signal wheeled(int delta)
    signal hovered(bool active)

    default property alias content: row.data

    implicitWidth: row.implicitWidth + 14
    implicitHeight: 28
    radius: 14
    color: slotHover.hovered ? Theme.chip : "transparent"
    border.width: slotHover.hovered ? 1 : 0
    border.color: Theme.accentSoft

    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
    }

    HoverHandler {
        id: slotHover
        onHoveredChanged: slot.hovered(hovered)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: (mouse) => slot.clicked(mouse)
        onWheel: (wheel) => slot.wheeled(wheel.angleDelta.y)
    }
}

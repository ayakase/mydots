// BandSlot.qml — a hoverable cluster inside the top bar.
import QtQuick
import QtQuick.Layouts
import "../../../core"

Rectangle {
    id: slot

    property alias spacing: row.spacing
    property bool highlighted: true

    signal clicked(var mouse)
    signal wheeled(int delta)
    signal hovered(bool active)

    default property alias content: row.data

    implicitWidth: row.implicitWidth + 16
    implicitHeight: 30
    radius: 15
    color: slotHover.hovered && slot.highlighted
        ? Theme.alpha(Theme.fg, 0.10) : "transparent"
    border.width: slotHover.hovered && slot.highlighted ? 1 : 0
    border.color: Theme.alpha(Theme.fg, 0.14)

    scale: slotHover.hovered && slot.highlighted ? 1.035 : 1

    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
    Behavior on scale {
        NumberAnimation { duration: Motion.dur(Motion.expressiveFastSpatial); easing.type: Motion.spatialSpline; easing.bezierCurve: Motion.emphasizedCurve }
    }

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

// Island.qml — một cục "viên thuốc" của bar: nền, viền, chứa các widget con.
import QtQuick
import QtQuick.Layouts
import "."
import "../../../core"

Rectangle {
    id: island

    property bool active: false
    property alias spacing: row.spacing

    signal clicked(var mouse)
    signal wheeled(int delta)

    default property alias content: row.data

    implicitWidth: row.implicitWidth + 20
    implicitHeight: 38
    radius: 14
    color: active ? Theme.chip : Theme.bg
    border.width: 1
    border.color: active ? Theme.accentSoft : Theme.line

    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
    Behavior on border.color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: (mouse) => island.clicked(mouse)
        onWheel: (wheel) => island.wheeled(wheel.angleDelta.y)
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
    }
}

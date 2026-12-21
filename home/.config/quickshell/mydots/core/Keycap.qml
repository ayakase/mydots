// Keycap.qml — small keyboard key badge.
import QtQuick
import "."

Rectangle {
    id: key

    property string label: ""
    property color tint: Theme.muted

    implicitWidth: text.implicitWidth + 14
    implicitHeight: 22
    radius: 6
    color: Theme.chip
    border.width: 1
    border.color: Theme.line

    Text {
        id: text
        anchors.centerIn: parent
        text: key.label
        color: key.tint
        font.family: Theme.font
        font.pixelSize: 10
    }
}

// ToggleChip.qml — compact on/off pill used for touchpad switches.
import QtQuick
import "."

Rectangle {
    id: root

    property string label: ""
    property bool on: false
    property bool focused: false
    signal toggled()

    implicitWidth: labelText.implicitWidth + 34
    implicitHeight: 28
    radius: 9
    color: root.on
        ? Theme.alpha(Theme.accent, 0.16)
        : (root.focused
            ? Theme.alpha(Theme.accent, 0.10)
            : (chipMouse.containsMouse ? Theme.alpha(Theme.fg, 0.07) : Theme.alpha(Theme.fg, 0.035)))
    border.width: root.focused ? 1.5 : 1
    border.color: (root.on || root.focused) ? Theme.accent : Theme.line

    Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }

    Rectangle {
        id: dot

        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: 7
        radius: 3.5
        color: root.on ? Theme.accent : Theme.alpha(Theme.fg, 0.24)
    }

    Text {
        id: labelText

        anchors.left: dot.right
        anchors.leftMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: root.on ? Theme.accent : Theme.fg
        font.family: Theme.font
        font.pixelSize: 10
        font.bold: root.on
    }

    MouseArea {
        id: chipMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
